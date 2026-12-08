local assert = require('assert')
local errno = require('errno')
local socketpair = require('testcase.socketpair')
local nonblock = require('testcase.nonblock')

local function test_nonblock_fd()
    local s1, s2 = assert(socketpair())
    local fd = s1:fd()

    -- test that the current state is returned without changing it
    assert.is_false(nonblock(fd))
    assert.is_false(s1:nonblock())

    -- test that the flag is set and the previous state is returned
    assert.is_false(nonblock(fd, true))
    assert.is_true(nonblock(fd))
    assert.is_true(s1:nonblock())

    -- test that a read that would block returns EAGAIN
    local data, err, again = s1:read()
    assert.is_nil(data)
    assert.is_nil(err)
    assert.is_true(again)

    -- test that the flag is cleared and the previous state is returned
    assert.is_true(nonblock(fd, false))
    assert.is_false(nonblock(fd))
    assert.is_false(s1:nonblock())
    s1:close()
    s2:close()
end

local function test_nonblock_file()
    local f = assert(io.tmpfile())

    -- test that the flag of the descriptor of a file object is set and cleared
    assert.is_false(nonblock(f))
    assert.is_false(nonblock(f, true))
    assert.is_true(nonblock(f))
    assert.is_true(nonblock(f, false))
    assert.is_false(nonblock(f))
    f:close()

    -- test that a closed file object returns EBADF
    local prev, err = nonblock(f)
    assert.is_nil(prev)
    assert.equal(err.type, errno.EBADF)
end

local function test_nonblock_invalid_arguments()
    -- test that an invalid descriptor returns EBADF
    local prev, err = nonblock(-1)
    assert.is_nil(prev)
    assert.equal(err.type, errno.EBADF)

    -- test that enabled must be a boolean
    err = assert.throws(nonblock, 0, 1)
    assert.match(err, 'boolean expected')

    -- test that fd must be an integer or a file object
    err = assert.throws(nonblock, 'foo')
    assert.match(err, 'FILE* expected')
end

test_nonblock_fd()
test_nonblock_file()
test_nonblock_invalid_arguments()
