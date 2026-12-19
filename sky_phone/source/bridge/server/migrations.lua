local completed_migrations = {}
local migration_callbacks = {}

local function build_column_definition(column)
    local data_type, attributes = column.type:match("^(%S+)%s*(.*)$")
    local definition = data_type

    if column.characterSet then
        definition = definition .. " CHARACTER SET " .. column.characterSet
    end
    if column.collation then
        definition = definition .. " COLLATE " .. column.collation
    end
    if attributes ~= "" then
        definition = definition .. " " .. attributes
    end

    return definition
end

local function build_create_query(table_definition)
    local definitions = {}
    for index = 1, #table_definition.columns do
        local column = table_definition.columns[index]
        definitions[#definitions + 1] = ("`%s` %s"):format(column.name, build_column_definition(column))
    end

    if table_definition.primaryKey then
        local primary_key = table_definition.primaryKey
        if type(primary_key) == "table" then
            local quoted_columns = {}
            for index = 1, #primary_key do
                quoted_columns[index] = ("`%s`"):format(primary_key[index])
            end
            definitions[#definitions + 1] = ("PRIMARY KEY (%s)"):format(table.concat(quoted_columns, ", "))
        else
            definitions[#definitions + 1] = ("PRIMARY KEY (`%s`)"):format(primary_key)
        end
    end
    for _, unique_key in ipairs(table_definition.uniqueKeys or {}) do
        definitions[#definitions + 1] = ("UNIQUE KEY `%s` %s"):format(unique_key.name, unique_key.columns)
    end
    for _, index in ipairs(table_definition.indexes or {}) do
        definitions[#definitions + 1] = ("INDEX `%s` %s"):format(index.name, index.columns)
    end
    for _, foreign_key in ipairs(table_definition.foreignKeys or {}) do
        definitions[#definitions + 1] = ("FOREIGN KEY (`%s`) REFERENCES %s"):format(
            foreign_key.column,
            foreign_key.references
        )
    end

    return ("CREATE TABLE IF NOT EXISTS `%s` (\n%s\n) %s"):format(
        table_definition.name,
        table.concat(definitions, ",\n"),
        table_definition.tableOptions or ""
    )
end

local function query_or_error(query, parameters, context)
    local success, result = pcall(Bridge.Database.Query, query, parameters)
    if not success then
        error(("[sky_phone] Database migration failed while %s: %s"):format(context, tostring(result)))
    end
    return result
end

local function column_key(table_name, column_name)
    return ("%s\0%s"):format(table_name:lower(), column_name:lower())
end

local function quote_identifier(identifier)
    return ("`%s`"):format(tostring(identifier):gsub("`", "``"))
end

-- Table names and definitions are scoped to a single migration. Manual LB
-- imports and apps enabled later always start with a fresh inventory.
function Bridge.Database.TableNames()
    local names = {}
    local rows = query_or_error("SHOW FULL TABLES", {}, "listing database tables")
    for _, row in ipairs(rows) do
        if (row.Table_type or row.table_type) == "BASE TABLE" then
            local name
            for key, value in pairs(row) do
                if key:lower():match("^tables_in_") then name = value break end
            end
            assert(name, "[sky_phone] Cannot identify database table.")
            names[name:lower()] = name
        end
    end
    return names
end

local function identifier(value)
    return value:match('^`([^`]+)`$') or value:match('^"([^"]+)"$') or value:match("^([%w_]+)$")
end

local function key_columns(list)
    local columns = {}
    for value in list:sub(2, -2):gmatch("[^,]+") do
        local name = identifier(value:match("^%s*(.-)%s*$"))
        assert(name, "[sky_phone] Cannot safely read foreign key columns.")
        columns[#columns + 1] = name
    end
    return columns
end

local function foreign_key(table_name, line)
    local constraint, source, target, destination, rules = line:match(
        "^%s*CONSTRAINT%s+(%S+)%s+FOREIGN KEY%s*(%b())%s+REFERENCES%s+([^%s%(]+)%s*(%b())(.*)$")
    local name = constraint and identifier(constraint)
    local referenced = target and identifier(target)
    assert(name and referenced, "[sky_phone] Cannot safely read foreign key on " .. table_name)
    local columns, references = key_columns(source), key_columns(destination)
    assert(#columns > 0 and #columns == #references, "[sky_phone] Incomplete foreign key on " .. table_name)
    local function action(event)
        local rule = rules:match("ON " .. event .. "%s+([A-Z ]+)")
        -- An omitted action is RESTRICT.
        if not rule then return "RESTRICT" end
        return rule:gsub("%s+ON .*$", ""):gsub("%s+$", "")
    end
    return {
        name = name, table_name = table_name, referenced_table_name = referenced,
        columns = columns, referenced_columns = references,
        update_rule = action("UPDATE"), delete_rule = action("DELETE"),
    }
end

-- SHOW CREATE exposes column names, index names and ordered constraints in
-- one round trip. Only positive matches replace more specific SHOW checks.
function Bridge.Database.TableDefinition(table_name)
    local quoted = quote_identifier(table_name)
    local row = query_or_error("SHOW CREATE TABLE " .. quoted, {}, "reading " .. table_name)[1]
    local sql = row and (row["Create Table"] or row["create table"])
    assert(sql and sql:match("^CREATE TABLE "), "[sky_phone] Cannot read definition of " .. table_name)
    local description = { columns = {}, indexes = {}, foreign_keys = {} }
    for line in sql:gmatch("[^\n]+") do
        local column, spec = line:match("^%s+`([^`]+)`%s+(.+)$")
        if column then
            description.columns[column:lower()] = {
                definition = spec:gsub(",$", ""),
                character_set = spec:match(" CHARACTER SET ([%w_]+)"),
                collation = spec:match(" COLLATE ([%w_]+)"),
            }
        elseif line:match("^%s*CONSTRAINT ") and line:find("FOREIGN KEY", 1, true) then
            local keys = description.foreign_keys
            keys[#keys + 1] = foreign_key(table_name, line)
        else
            local key = line:match("^%s+KEY%s+`([^`]+)`") or line:match("^%s+UNIQUE KEY%s+`([^`]+)`")
            if key then description.indexes[key:lower()] = true end
        end
    end
    return description
end

local function read_details(name, description, required)
    -- Character sets inherited from a table default are omitted from SHOW
    -- CREATE. Resolve them before deciding to alter a constrained column.
    for _, column in ipairs(required) do
        local current = description.columns[column.name:lower()]
        if not current or (column.characterSet and not current.character_set) or (column.collation and not current.collation) then
            local rows = query_or_error("SHOW FULL COLUMNS FROM " .. quote_identifier(name), {}, "reading columns of " .. name)
            assert(rows[1], "[sky_phone] No column metadata for " .. name)
            for _, row in ipairs(rows) do
                local field = (row.Field or row.field):lower()
                local entry = description.columns[field] or {}
                entry.collation = row.Collation or row.collation
                entry.character_set = entry.collation and entry.collation:match("^([^_]+)_")
                description.columns[field] = entry
            end
            break
        end
    end
end

local function inspect_tables(names, descriptions, definitions)
    if not names[1] then return end
    local remaining = math.min(4, #names)
    local done, failure, cursor = promise.new(), nil, 0
    for worker = 1, remaining do
        CreateThread(function()
            local ok, reason = pcall(function()
                while not failure and cursor < #names do
                    cursor = cursor + 1
                    local name = names[cursor]
                    local key = name:lower()
                    local details = Bridge.Database.TableDefinition(name)
                    if definitions[key] then
                        read_details(name, details, definitions[key].columns)
                        descriptions[key] = details
                    else
                        -- External constraints are checked only for an actual
                        -- collation change. Retain no unrelated column data.
                        descriptions[key] = { foreign_keys = details.foreign_keys }
                    end
                end
            end)
            if not ok then failure = tostring(reason) end
            remaining = remaining - 1
            if remaining == 0 then done:resolve(true) end
        end)
    end
    Citizen.Await(done)
    if failure then error(failure, 0) end
end

local startup_tables

local valid_foreign_key_rules = {
    CASCADE = true,
    ["NO ACTION"] = true,
    RESTRICT = true,
    ["SET DEFAULT"] = true,
    ["SET NULL"] = true,
}

local function build_foreign_key_definition(foreign_key)
    local columns = {}
    local referenced_columns = {}
    for index = 1, #foreign_key.columns do
        columns[index] = quote_identifier(foreign_key.columns[index])
        referenced_columns[index] = quote_identifier(foreign_key.referenced_columns[index])
    end

    local update_rule = tostring(foreign_key.update_rule):upper()
    local delete_rule = tostring(foreign_key.delete_rule):upper()
    if not valid_foreign_key_rules[update_rule] or not valid_foreign_key_rules[delete_rule] then
        error(("[sky_phone] Cannot preserve foreign key '%s': unsupported referential action."):format(
            tostring(foreign_key.name)
        ))
    end

    return ("CONSTRAINT %s FOREIGN KEY (%s) REFERENCES %s (%s) ON DELETE %s ON UPDATE %s"):format(
        quote_identifier(foreign_key.name),
        table.concat(columns, ", "),
        quote_identifier(foreign_key.referenced_table_name),
        table.concat(referenced_columns, ", "),
        delete_rule,
        update_rule
    )
end

local function foreign_key_touches_columns(foreign_key, changed_columns)
    for index = 1, #foreign_key.columns do
        if changed_columns[column_key(foreign_key.table_name, foreign_key.columns[index])]
            or changed_columns[column_key(foreign_key.referenced_table_name, foreign_key.referenced_columns[index])] then
            return true
        end
    end
    return false
end

local function desired_foreign_key_target(references)
    local table_name, column_list = references:match("^%s*`([^`]+)`%s*%(([^%)]+)%)")
    local column_name = column_list and column_list:match("^%s*`([^`]+)`%s*$")
    if not table_name or not column_name then
        error(("[sky_phone] Unsupported foreign key reference definition: %s"):format(tostring(references)))
    end
    return table_name, column_name
end

local function ensure_index(table_name, index_name, columns, options, details)
    local quoted = quote_identifier(table_name)
    if details and details.indexes[index_name:lower()] then return false end
    if not details then
        local tables = query_or_error("SHOW TABLE STATUS WHERE `Name` = ?", { table_name }, "checking " .. table_name)
        if not tables[1] then return false end
    end
    local rows = query_or_error("SHOW INDEX FROM " .. quoted .. " WHERE `Key_name` = ?", { index_name }, "checking " .. index_name)
    if rows[1] then return false end
    local index_type = options and options.unique and "UNIQUE KEY" or "INDEX"
    query_or_error(
        ("ALTER TABLE %s ADD %s %s %s"):format(quoted, index_type, quote_identifier(index_name), columns),
        {},
        ("adding index '%s'"):format(index_name)
    )
    if details then details.indexes[index_name:lower()] = true end
    Bridge.Debug("info", "[sky_phone] Added database index '%s' to '%s'.", index_name, table_name)
    return true
end

function Bridge.Database.EnsureIndex(table_name, index_name, columns, options)
    local details = startup_tables and startup_tables[table_name:lower()]
    return ensure_index(table_name, index_name, columns, options, details)
end

function Bridge.Database.EnsureColumnType(table_name, field, definition)
    local details = startup_tables and startup_tables[table_name] or Bridge.Database.TableDefinition(table_name)
    local column = details.columns[field]
    local expected = definition:gsub("^%a+", string.lower):gsub(", ", ","):gsub("CURRENT_TIMESTAMP", "current_timestamp")
    if column and column.definition == expected then return end
    query_or_error(("ALTER TABLE %s MODIFY COLUMN %s %s"):format(
        quote_identifier(table_name), quote_identifier(field), definition
    ), {}, "updating " .. table_name .. "." .. field)
    if column then column.definition = expected end
end

function Bridge.Database.Migrate(migration_name, schema, existing_tables)
    existing_tables = existing_tables or Bridge.Database.TableNames()
    local names, schema_tables, descriptions = {}, {}, {}
    for _, definition in ipairs(schema) do
        local key = definition.name:lower()
        schema_tables[key] = definition
        if existing_tables[key] then names[#names + 1] = existing_tables[key] end
    end
    inspect_tables(names, descriptions, schema_tables)

    local changed_columns = {}
    for _, table_definition in ipairs(schema) do
        local table_name = table_definition.name:lower()
        if existing_tables[table_name] then
            local columns = descriptions[table_name].columns
            for _, column in ipairs(table_definition.columns) do
                local current = columns[column.name:lower()]
                if current and ((column.characterSet and current.character_set ~= column.characterSet)
                    or (column.collation and current.collation ~= column.collation)) then
                    changed_columns[column_key(table_definition.name, column.name)] = true
                end
            end
        end
    end

    local preserved_foreign_keys = {}
    if next(changed_columns) then
        local external = {}
        for key, name in pairs(existing_tables) do
            if not descriptions[key] then external[#external + 1] = name end
        end
        inspect_tables(external, descriptions, schema_tables)
        for key, entry in pairs(descriptions) do
            for _, foreign_key in ipairs(entry.foreign_keys) do
                if foreign_key_touches_columns(foreign_key, changed_columns) then
                    if not schema_tables[key] or not schema_tables[foreign_key.referenced_table_name:lower()] then
                        error(("[sky_phone] Cannot update a column referenced outside this migration: %s.%s.")
                            :format(foreign_key.table_name, foreign_key.name))
                    end
                    -- Validate every definition before dropping the first constraint.
                    foreign_key.definition = build_foreign_key_definition(foreign_key)
                    preserved_foreign_keys[#preserved_foreign_keys + 1] = foreign_key
                end
            end
        end

        for _, foreign_key in ipairs(preserved_foreign_keys) do
            query_or_error(
                ("ALTER TABLE %s DROP FOREIGN KEY %s"):format(
                    quote_identifier(foreign_key.table_name),
                    quote_identifier(foreign_key.name)
                ),
                {},
                ("temporarily removing foreign key '%s.%s'"):format(foreign_key.table_name, foreign_key.name)
            )
        end
    end

    for _, table_definition in ipairs(schema) do
        local table_name = table_definition.name:lower()
        if not existing_tables[table_name] then
            query_or_error(build_create_query(table_definition), {}, ("creating table '%s'"):format(table_definition.name))
            descriptions[table_name] = Bridge.Database.TableDefinition(table_definition.name)
            Bridge.Debug("info", "[sky_phone] Created database table '%s'.", table_definition.name)
        else
            local columns = descriptions[table_name].columns
            for _, column in ipairs(table_definition.columns) do
                local current = columns[column.name:lower()]
                local definition = build_column_definition(column)
                if not current then
                    query_or_error(
                        ("ALTER TABLE `%s` ADD COLUMN `%s` %s"):format(table_definition.name, column.name, definition),
                        {},
                        ("adding column '%s.%s'"):format(table_definition.name, column.name)
                    )
                elseif (column.characterSet and current.character_set ~= column.characterSet)
                    or (column.collation and current.collation ~= column.collation) then
                    query_or_error(
                        ("ALTER TABLE `%s` MODIFY COLUMN `%s` %s"):format(table_definition.name, column.name, definition),
                        {},
                        ("updating column '%s.%s'"):format(table_definition.name, column.name)
                    )
                end
            end

            for _, index in ipairs(table_definition.indexes or {}) do
                ensure_index(table_definition.name, index.name, index.columns, nil, descriptions[table_name])
            end
        end
    end

    for _, foreign_key in ipairs(preserved_foreign_keys) do
        query_or_error(
            ("ALTER TABLE %s ADD %s"):format(
                quote_identifier(foreign_key.table_name),
                foreign_key.definition
            ),
            {},
            ("restoring foreign key '%s.%s'"):format(foreign_key.table_name, foreign_key.name)
        )
    end

    local existing_foreign_key_columns = {}
    local existing_foreign_key_targets = {}
    for _, definition in ipairs(schema) do
        local entry = descriptions[definition.name:lower()]
        for _, foreign_key in ipairs(entry.foreign_keys) do
            for index = 1, #foreign_key.columns do
                local key = column_key(foreign_key.table_name, foreign_key.columns[index])
                existing_foreign_key_columns[key] = true
                existing_foreign_key_targets[("%s\0%s\0%s"):format(
                    key,
                    foreign_key.referenced_table_name:lower(),
                    foreign_key.referenced_columns[index]:lower()
                )] = true
            end
        end
    end

    for _, table_definition in ipairs(schema) do
        for _, foreign_key in ipairs(table_definition.foreignKeys or {}) do
            local referenced_table_name, referenced_column_name = desired_foreign_key_target(foreign_key.references)
            local key = column_key(table_definition.name, foreign_key.column)
            local target_key = ("%s\0%s\0%s"):format(
                key,
                referenced_table_name:lower(),
                referenced_column_name:lower()
            )
            if not existing_foreign_key_targets[target_key] then
                if existing_foreign_key_columns[key] then
                    error((
                        "[sky_phone] Column '%s.%s' has a foreign key that does not match the migration schema."
                    ):format(table_definition.name, foreign_key.column))
                end

                query_or_error(
                    ("ALTER TABLE %s ADD FOREIGN KEY (%s) REFERENCES %s"):format(
                        quote_identifier(table_definition.name),
                        quote_identifier(foreign_key.column),
                        foreign_key.references
                    ),
                    {},
                    ("restoring missing foreign key for '%s.%s'"):format(table_definition.name, foreign_key.column)
                )
                existing_foreign_key_columns[key] = true
                existing_foreign_key_targets[target_key] = true
            end
        end
    end

    if migration_name == "sky_phone" then startup_tables = descriptions end
end

function Bridge.Database.CompleteMigration(migration_name)
    if migration_name == "sky_phone" then startup_tables = nil end
    if completed_migrations[migration_name] then
        error(("[sky_phone] Database migration '%s' was completed more than once."):format(tostring(migration_name)))
    end

    completed_migrations[migration_name] = true
    local callbacks = migration_callbacks[migration_name] or {}
    migration_callbacks[migration_name] = nil

    Bridge.Debug("info", "[sky_phone] Database migration '%s' completed.", migration_name)
    local failures = 0
    for index = 1, #callbacks do
        -- The schema has completed. One broken module must not discard the
        -- remaining modules' initialization callbacks, including public reads.
        local success, reason = xpcall(callbacks[index], debug.traceback)
        if not success then
            failures = failures + 1
            Bridge.Debug("error", "[sky_phone] Initialization callback %d after migration '%s' failed: %s",
                index, migration_name, tostring(reason))
        end
    end
    if failures > 0 then
        error(("[sky_phone] %d module initialization callback(s) failed after migration '%s'; see errors above.")
            :format(failures, migration_name))
    end
end

function Bridge.Database.AfterMigration(migration_name, callback)
    if type(callback) ~= "function" then
        error("[sky_phone] Database migration callback must be a function.")
    end
    if completed_migrations[migration_name] then
        callback()
        return
    end

    migration_callbacks[migration_name] = migration_callbacks[migration_name] or {}
    migration_callbacks[migration_name][#migration_callbacks[migration_name] + 1] = callback
end

function Bridge.Database.AwaitMigration(migration_name)
    if completed_migrations[migration_name] then
        return true
    end

    Bridge.Debug("error", "[sky_phone] Database migration '%s' has not completed.", tostring(migration_name))
    return false
end
