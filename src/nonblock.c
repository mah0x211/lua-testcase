/**
 *  Copyright (C) 2026 Masatoshi Fukunaga
 *
 *  Permission is hereby granted, free of charge, to any person obtaining a
 *  copy of this software and associated documentation files (the "Software"),
 *  to deal in the Software without restriction, including without limitation
 *  the rights to use, copy, modify, merge, publish, distribute, sublicense,
 *  and/or sell copies of the Software, and to permit persons to whom the
 *  Software is furnished to do so, subject to the following conditions:
 *
 *  The above copyright notice and this permission notice shall be included in
 *  all copies or substantial portions of the Software.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 *  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 *  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.  IN NO EVENT SHALL
 *  THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 *  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
 *  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
 *  DEALINGS IN THE SOFTWARE.
 */
// depend
#include "lua_errno.h"
// lua
#include <lauxlib.h>
#include <lualib.h>
// system
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>

// returns NULL if the file handle is closed
static inline FILE *checkfile(lua_State *L, int idx)
{
#if LUA_VERSION_NUM >= 502
    // a closed stream keeps the pointer to the freed FILE and has no closef
    luaL_Stream *stream =
        (luaL_Stream *)luaL_checkudata(L, idx, LUA_FILEHANDLE);
    return stream->closef ? stream->f : NULL;
#else
    return *(FILE **)luaL_checkudata(L, idx, LUA_FILEHANDLE);
#endif
}

static int nonblock_lua(lua_State *L)
{
    int should_change = lua_gettop(L) > 1;
    int enabled       = 0;
    int fd            = -1;
    int flags         = 0;

    if (lua_isnumber(L, 1)) {
        fd = luaL_checkinteger(L, 1);
    } else {
        FILE *fp = checkfile(L, 1);
        if (fp) {
            fd = fileno(fp);
        }
    }
    if (should_change) {
        luaL_checktype(L, 2, LUA_TBOOLEAN);
        enabled = lua_toboolean(L, 2);
    }

    flags = fcntl(fd, F_GETFL);
    if (flags == -1) {
        lua_pushnil(L);
        lua_errno_new(L, errno, "fcntl");
        return 2;
    }

    if (should_change) {
        int newflags = enabled ? flags | O_NONBLOCK : flags & ~O_NONBLOCK;
        if (newflags != flags && fcntl(fd, F_SETFL, newflags) == -1) {
            lua_pushnil(L);
            lua_errno_new(L, errno, "fcntl");
            return 2;
        }
    }

    lua_pushboolean(L, flags & O_NONBLOCK);
    return 1;
}

LUALIB_API int luaopen_testcase_nonblock(lua_State *L)
{
    lua_errno_loadlib(L);
    lua_pushcfunction(L, nonblock_lua);
    return 1;
}
