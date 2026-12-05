require('luacov')
local getcwd = require('testcase.getcwd')
local assert = require('assert')
local CWD = assert(getcwd())

local function test_chdir()
    local fs = require('testcase.filesystem')

    -- test that change working directory to './test'
    local err = fs.chdir('./test')
    assert(not err, err)
    local wd = assert(getcwd())
    assert.equal(wd, CWD .. '/test')

    -- test that change working directory to initial working directory
    err = fs.chdir()
    assert(not err, err)
    wd = assert(getcwd())
    assert.equal(wd, CWD)

    -- test that returns error if cannot change working directory
    assert(fs.chdir('foobarbaz'), 'chdir to "foobarbaz"')
end

local function test_getfiles()
    local fs = require('testcase.filesystem')

    -- test that returns list of a file with suffix '_test.lua'
    local files, err = fs.getfiles('.')
    assert(not err, err)
    assert.equal(files, {
        './example/example_test.lua',
        './test/cli_hooks_test.lua',
        './test/cli_test.lua',
        './test/close_test.lua',
        './test/eval_test.lua',
        './test/exit_test.lua',
        './test/filesystem_test.lua',
        './test/getopts_test.lua',
        './test/getpid_test.lua',
        './test/iohook_test.lua',
        './test/nonblock_test.lua',
        './test/printer_test.lua',
        './test/readdir_test.lua',
        './test/registry_test.lua',
        './test/rlimit_test.lua',
        './test/runner_test.lua',
        './test/shutdown_test.lua',
        './test/signal_test.lua',
        './test/socketpair_test.lua',
        './test/stat_test.lua',
        './test/testcase_test.lua',
        './test/timer_test.lua',
        './test/xpcall_test.lua',
    })

    -- test that returns files only contains pathname
    files, err = fs.getfiles('./test/testall.lua')
    assert(not err, err)
    assert.equal(files, {
        './test/testall.lua',
    })

    -- test that returns nil if pathname is not found
    files, err = fs.getfiles('./foobarbaz')
    assert.is_nil(err)
    assert.is_nil(files)

    -- test that returns list of a file with suffix '.md'
    files, err = fs.getfiles('.', '.md')
    assert(not err, err)
    assert.equal(files, {
        './README.md',
    })

    -- test that throws an error with invalid suffix
    err = assert.throws(function()
        fs.getfiles('.', 1)
    end)
    assert.match(err, 'suffix must be string')
end

local function test_getstat()
    local fs = require('testcase.filesystem')

    -- test that returns stat
    local stat, err = fs.getstat('./test')
    assert(not err, err)
    assert.equal({
        realpath = stat.realpath,
        type = stat.type,
    }, {
        realpath = CWD .. '/test',
        type = 'directory',
    })

    -- test that the initial working directory has an empty relative pathname
    stat, err = fs.getstat(CWD)
    assert.is_nil(err)
    assert.equal(stat.pathname, '')

    -- test that returns nil
    stat, err = fs.getstat('./foobarbaz')
    assert(not err, err)
    assert(not stat, 'getstat() returns not nil')
end

local function shell_quote(s)
    return "'" .. string.gsub(s, "'", "'\\''") .. "'"
end

local function write_file(pathname, content)
    local f = assert(io.open(pathname, 'w'))
    assert(f:write(content))
    assert(f:close())
end

local function test_cwd_path_boundaries()
    local base = os.tmpname()
    os.remove(base)
    local ok, err = pcall(function()
        local status = os.execute('mkdir ' .. shell_quote(base))
        assert(status == true or status == 0)
        base = assert(require('testcase.realpath')(base))
        local project = base .. '/project'
        local sibling = base .. '/project-other'
        status = os.execute('mkdir ' .. shell_quote(project) .. ' ' ..
                                shell_quote(sibling))
        assert(status == true or status == 0)
        write_file(project .. '/inside_test.lua', '')
        write_file(sibling .. '/outside_test.lua', [[
local testcase = require('testcase')
function testcase.outside()
    print('SIBLING_TEST_RAN')
end
]])

        local script = base .. '/check.lua'
        local output_file = base .. '/output.log'
        write_file(script, string.format([[
local assert = require('assert')
local fs = require('testcase.filesystem')
local project, sibling = %q, %q
local files, err = fs.getfiles(sibling .. '/outside_test.lua')
assert.is_nil(err)
assert.equal(files, {sibling .. '/outside_test.lua'})
files, err = fs.getfiles(sibling)
assert.is_nil(err)
assert.equal(files, {sibling .. '/outside_test.lua'})
local info = assert(fs.getstat(sibling .. '/outside_test.lua'))
assert.equal(info.pathname, sibling .. '/outside_test.lua')
assert.equal(info.dirname, sibling)
files, err = fs.getfiles(project)
assert.is_nil(err)
assert.equal(files, {'inside_test.lua'})
files, err = fs.getfiles(project .. '/inside_test.lua')
assert.is_nil(err)
assert.equal(files, {'inside_test.lua'})
]], project, sibling))
        status = os.execute('cd ' .. shell_quote(project) .. ' && lua ' ..
                                shell_quote(script) .. ' > ' ..
                                shell_quote(output_file) .. ' 2>&1')
        local f = assert(io.open(output_file))
        local output = assert(f:read('*a'))
        assert(f:close())
        assert(status == true or status == 0, output)

        write_file(script, string.format([[
local assert = require('assert')
local fs = require('testcase.filesystem')
local files, err = fs.getfiles(%q)
assert.is_nil(err)
assert.equal(files, {%q})
assert.equal(assert(fs.getstat('/')).pathname, '')
]], project .. '/inside_test.lua',
                        string.sub(project, 2) .. '/inside_test.lua'))
        status = os.execute('cd / && lua ' .. shell_quote(script) .. ' > ' ..
                                shell_quote(output_file) .. ' 2>&1')
        f = assert(io.open(output_file))
        output = assert(f:read('*a'))
        assert(f:close())
        assert(status == true or status == 0, output)

        status = os.execute('cd ' .. shell_quote(project) .. ' && lua ' ..
                                shell_quote(CWD .. '/bin/testcase.lua') ..
                                ' ' .. shell_quote(sibling) .. ' > ' ..
                                shell_quote(output_file) .. ' 2>&1')
        f = assert(io.open(output_file))
        output = assert(f:read('*a'))
        assert(f:close())
        assert(status == true or status == 0, output)
        assert.match(output, 'SIBLING_TEST_RAN')
    end)
    for _, suffix in ipairs({
        '/check.lua',
        '/output.log',
        '/project/inside_test.lua',
        '/project-other/outside_test.lua',
        '/project',
        '/project-other',
        '',
    }) do
        os.remove(base .. suffix)
    end
    assert(ok, err)
end

test_chdir()
test_getfiles()
test_getstat()
test_cwd_path_boundaries()
