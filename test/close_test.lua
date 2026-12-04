local assert = require('assert')
local errno = require('errno')
local close = require('testcase.close')

local function test_close()
    local f = assert(io.tmpfile())

    -- test that close a file descriptor
    assert(close(f))
    local _, err = f:close()
    assert.is_nil(_)
    assert.match(err, errno.EBADF.message)
end

local function test_close_file_with_reused_descriptor()
    local f = assert(io.tmpfile())
    assert(close(f))
    -- NOTE: open(2) returns the lowest unused descriptor, so this file reuses
    -- the descriptor closed above
    local other = assert(io.tmpfile())

    -- test that I/O on the file fails as if its descriptor was closed
    -- externally, without reaching the other file
    local s, err = f:read('*a')
    assert.is_nil(s)
    assert.match(err, errno.EBADF.message)

    -- test that closing the file does not close the reused descriptor
    s, err = f:close()
    assert.is_nil(s)
    assert.match(err, errno.EBADF.message)
    assert(other:write('hello'))
    assert(other:flush())
    other:close()

    -- test that collecting the file does not close the reused descriptor
    do
        local g = assert(io.tmpfile())
        assert(close(g))
    end
    other = assert(io.tmpfile())
    collectgarbage()
    collectgarbage()
    assert(other:write('hello'))
    assert(other:flush())
    other:close()
end

test_close()
test_close_file_with_reused_descriptor()
