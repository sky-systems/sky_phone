local oxmysql = exports.oxmysql
local resource_name = GetCurrentResourceName()

-- The manifest starts oxmysql first. Its exports wait for the connection pool.
local function bind_export(method, query_type)
    return function(query, parameters)
        if type(query) ~= query_type then
            error(("[sky_phone] Expected a %s query, got %s."):format(query_type, type(query)), 2)
        end
        if parameters and type(parameters) ~= "table" then
            error(("[sky_phone] Expected a parameter table, got %s."):format(type(parameters)), 2)
        end

        local pending = promise.new()
        -- Request callback errors so SQL failures reject, while a rollback resolves to false.
        method(oxmysql, query, parameters or {}, function(result, err)
            if err then
                pending:reject(err)
            else
                pending:resolve(result)
            end
        end, resource_name, true)
        return Citizen.Await(pending)
    end
end

Bridge.Database.Query = bind_export(oxmysql.query, "string")
Bridge.Database.Single = bind_export(oxmysql.single, "string")
Bridge.Database.Update = bind_export(oxmysql.update, "string")
local transaction = bind_export(oxmysql.transaction, "table")

function Bridge.Database.Transaction(statements)
    local queries = {}
    for index = 1, #statements do
        local statement = statements[index]
        queries[index] = {
            query = statement.query,
            values = statement.params or statement.values or {},
        }
    end

    return transaction(queries)
end
