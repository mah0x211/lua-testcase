require('luacov')
local assert = require('assert')
local readdir = require('testcase.readdir')

local function shell_quote(s)
    return "'" .. string.gsub(s, "'", "'\\''") .. "'"
end

local function with_directory(nfiles, fn)
    local pathname = os.tmpname()
    os.remove(pathname)
    local ok, err = pcall(function()
        local status = os.execute('mkdir ' .. shell_quote(pathname))
        assert(status == true or status == 0)
        for i = 1, nfiles do
            local f = assert(io.open(pathname .. '/entry_' .. i, 'w'))
            assert(f:close())
        end
        fn(pathname)
    end)
    for i = 1, nfiles do
        os.remove(pathname .. '/entry_' .. i)
    end
    os.remove(pathname)
    assert(ok, err)
end

local function test_entries()
    with_directory(3, function(pathname)
        local names = {}
        local err = readdir(pathname, function(name)
            if name ~= '.' and name ~= '..' then
                names[#names + 1] = name
            end
        end)
        assert.is_nil(err)
        table.sort(names)
        assert.equal(names, {'entry_1', 'entry_2', 'entry_3'})
    end)
end

local function test_bounded_stack_memory()
    with_directory(4096, function(pathname)
        local count = 0
        local nfiles = 0
        local first, last
        local err = readdir(pathname, function(name)
            count = count + 1
            if name ~= '.' and name ~= '..' then
                nfiles = nfiles + 1
            end
            if count % 128 == 0 then
                collectgarbage('collect')
                last = collectgarbage('count')
                if count == 128 then
                    first = last
                end
            end
        end)
        assert.is_nil(err)
        assert.equal(nfiles, 4096)
        -- Measure while the C frame is still active: its stack is discarded
        -- on return. Collect strings regularly to isolate retained stack use.
        assert.less(last - first, 16, 'directory iteration retains Lua stack')
    end)
end

local function test_early_return()
    with_directory(3, function(pathname)
        for _, value in ipairs({false, 'stop', {}}) do
            local calls = 0
            local result = readdir(pathname, function()
                calls = calls + 1
                return value
            end)
            assert(result == value)
            assert.equal(calls, 1)
        end
    end)
end

local function test_callback_error()
    with_directory(1, function(pathname)
        local err = readdir(pathname, function()
            error('READDIR_CALLBACK_ERROR', 0)
        end)
        assert(err)
        assert.match(tostring(err), 'READDIR_CALLBACK_ERROR')
    end)
end

local function test_missing_directory()
    with_directory(0, function(pathname)
        local err = readdir(pathname .. '/missing', function()
            error('callback must not run')
        end)
        assert(err)
        assert.equal(err.type, require('errno').ENOENT)
    end)
end

test_entries()
test_bounded_stack_memory()
test_early_return()
test_callback_error()
test_missing_directory()
