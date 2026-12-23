PLATFORM ?= $(shell uname -s)
ARCH ?= $(shell uname -m)

APPLICATION_NAME := editor2
APPLICATION := $(APPLICATION_NAME).$(ARCH)

BUILD_DIR_BASE := build
BUILD_DIR := $(BUILD_DIR_BASE)/$(PLATFORM)/$(ARCH)
SRC_DIR := src
SRC_SUBDIRS := windows dialogs utils map scripts asset_sources

DEFINES := __USE_XOPEN _GNU_SOURCE
INC_DIRS += $(SRC_DIR)

LIBS := m SDL2 stdc++
LIB_DIRS ?=

RES ?= windres

PKG_CONFIG ?= pkg-config

#CC := gcc
CXX ?= g++
STRIP ?= strip

ifdef CROSS_COMPILE
    CC := $(CROSS_COMPILE)$(CC)
    CXX := $(CROSS_COMPILE)$(CXX)
    PKG_CONFIG := $(CROSS_COMPILE)$(PKG_CONFIG)
    RES := $(CROSS_COMPILE)$(RES)
    STRIP := $(CROSS_COMPILE)$(STRIP)
endif

CCFLAGS += -Wall -Wextra -std=gnu23 -Wstrict-prototypes

LD := $(CC)
LDFLAGS += -pthread

EXTERN_FLAGS := -O2

ifeq ($(CONFIG),release)
    DEFINES += NDEBUG
    CCFLAGS += -O2 -flto
    LDFLAGS += -flto
    EXTERN_FLAGS += -flto
else
    DEFINES += _DEBUG
    CCFLAGS += -ggdb
    LDFLAGS += -fno-lto
endif

ifdef PROFILE
    CCFLAGS += -fno-omit-frame-pointer
endif

ifeq ($(OS),Windows_NT)
    MINGW = 1
endif

ifdef MINGW
    LIBS += dinput8 dxguid dxerr8 user32 gdi32 winmm imm32 ole32 oleaut32 shell32 setupapi version uuid ws2_32 iphlpapi comctl32 gdi32 comdlg32 opengl32
    APPLICATION := $(APPLICATION).exe
    LDFLAGS += -static
    ifndef NO_PKGCONFIG
        SDL_INC += $(shell $(PKG_CONFIG) --cflags sdl2)
    endif
    ifeq ($(CONFIG),release)
        LDFLAGS += -mwindows
    else
        LDFLAGS += -mconsole
    endif
else
    ifeq ($(PLATFORM),Linux)
        LIBS += GL dl
        CCFLAGS += $(shell $(PKG_CONFIG) --cflags sdl2)
        LDFLAGS += $(shell $(PKG_CONFIG) --libs sdl2)
        SDL_INC += $(shell $(PKG_CONFIG) --cflags sdl2)
        DEFINES +=
        LUA_DEF += -DLUA_USE_POSIX
        ifdef SANITIZE
            CCFLAGS += -fsanitize=address
            LDFLAGS += -fsanitize=address
        endif
    endif
    ifeq ($(PLATFORM),Darwin)
    endif
    ifeq ($(PLATFORM),FreeBSD)
    endif
endif

# SRCS := $(wildcard $(SRC_DIR)/*.c)
SRCS := $(wildcard $(SRC_DIR)/*.c) $(foreach pat,$(SRC_SUBDIRS),$(wildcard $(SRC_DIR)/$(pat)/*.c))
OBJS := $(patsubst $(SRC_DIR)/%.c,$(BUILD_DIR)/%.o,$(SRCS))

RES_DIR := resources
RES_PATH := $(SRC_DIR)/$(RES_DIR)

RES_SRC := $(SRC_DIR)/$(RES_DIR)/resources.c
RES_OBJ := $(BUILD_DIR)/$(RES_DIR)/resources.o
RESOURCES := $(wildcard $(RES_PATH)/*.ttf) $(wildcard $(RES_PATH)/*.vs) $(wildcard $(RES_PATH)/*.fs) # TODO add more resources as dependencies (e.g. images, etc...)

BUILD_DIRS := $(addprefix $(BUILD_DIR)/,$(SRC_SUBDIRS)) $(BUILD_DIR)/$(RES_DIR)

# 3rd party libraries

EXTERN_DIR := extern

# GLAD
GLAD_DIR := $(EXTERN_DIR)/glad
GLAD_SRC := $(GLAD_DIR)/src/gl.c
GLAD_OBJ := $(BUILD_DIR)/$(GLAD_DIR)/gl.o

INC_DIRS += $(GLAD_DIR)/include
BUILD_DIRS += $(BUILD_DIR)/$(GLAD_DIR)

# tsoding
INC_DIRS += $(EXTERN_DIR)/tsoding

# tiny regular expression
RE_DIR := $(EXTERN_DIR)/re
RE_SRC := $(RE_DIR)/re.c
RE_OBJ := $(BUILD_DIR)/$(RE_DIR)/re.o

INC_DIRS += $(RE_DIR)
BUILD_DIRS += $(BUILD_DIR)/$(RE_DIR)

# imguifiledialog
IGFD_DIR := $(EXTERN_DIR)/imguifiledialog
IGFD_SRC := $(IGFD_DIR)/ImGuiFileDialog.cpp
IGFD_OBJ := $(BUILD_DIR)/$(IGFD_DIR)/ImGuiFileDialog.o

INC_DIRS += $(IGFD_DIR)
BUILD_DIRS += $(BUILD_DIR)/$(IGFD_DIR)

# cimgui
CIMGUI_DIR := $(EXTERN_DIR)/cimgui
CIMGUI_SRCS := $(CIMGUI_DIR)/cimgui.cpp
CIMGUI_SRCS += $(CIMGUI_DIR)/imgui/backends/imgui_impl_sdl2.cpp $(CIMGUI_DIR)/imgui/backends/imgui_impl_opengl3.cpp
CIMGUI_SRCS += $(CIMGUI_DIR)/imgui/imgui.cpp $(CIMGUI_DIR)/imgui/imgui_demo.cpp $(CIMGUI_DIR)/imgui/imgui_draw.cpp $(CIMGUI_DIR)/imgui/imgui_tables.cpp $(CIMGUI_DIR)/imgui/imgui_widgets.cpp
CIMGUI_OBJS := $(patsubst $(CIMGUI_DIR)/%.cpp, $(BUILD_DIR)/$(CIMGUI_DIR)/%.o, $(CIMGUI_SRCS))

INC_DIRS += $(CIMGUI_DIR) $(CIMGUI_DIR)/generator/output $(CIMGUI_DIR)/imgui
BUILD_DIRS += $(BUILD_DIR)/$(CIMGUI_DIR) $(BUILD_DIR)/$(CIMGUI_DIR)/imgui $(BUILD_DIR)/$(CIMGUI_DIR)/imgui/backends

# triang
TRIANG_DIR := $(EXTERN_DIR)/triangulate
TRIANG_SRC := $(TRIANG_DIR)/triangulate.cpp
TRIANG_OBJ := $(BUILD_DIR)/$(TRIANG_DIR)/triangulate.o

INC_DIRS += $(TRIANG_DIR)
BUILD_DIRS += $(BUILD_DIR)/$(TRIANG_DIR)

EARCUT_INC := $(TRIANG_DIR)/earcut/include

# incbin
INCBIN_DIR := $(EXTERN_DIR)/incbin
INC_DIRS += $(INCBIN_DIR)

# cglm
CGLM_DIR := $(EXTERN_DIR)/cglm
INC_DIRS += $(CGLM_DIR)/include

# lua
LUA_DIR := $(EXTERN_DIR)/lua-5.4.8
LUA_SRCS := $(LUA_DIR)/src/lapi.c $(LUA_DIR)/src/lcode.c $(LUA_DIR)/src/lctype.c $(LUA_DIR)/src/ldebug.c $(LUA_DIR)/src/ldo.c $(LUA_DIR)/src/ldump.c $(LUA_DIR)/src/lfunc.c $(LUA_DIR)/src/lgc.c $(LUA_DIR)/src/llex.c $(LUA_DIR)/src/lmem.c $(LUA_DIR)/src/lobject.c $(LUA_DIR)/src/lopcodes.c $(LUA_DIR)/src/lparser.c $(LUA_DIR)/src/lstate.c $(LUA_DIR)/src/lstring.c $(LUA_DIR)/src/ltable.c $(LUA_DIR)/src/ltm.c $(LUA_DIR)/src/lundump.c $(LUA_DIR)/src/lvm.c $(LUA_DIR)/src/lzio.c
LUA_SRCS += $(LUA_DIR)/src/lauxlib.c $(LUA_DIR)/src/lbaselib.c $(LUA_DIR)/src/lcorolib.c $(LUA_DIR)/src/ldblib.c $(LUA_DIR)/src/liolib.c $(LUA_DIR)/src/lmathlib.c $(LUA_DIR)/src/loadlib.c $(LUA_DIR)/src/loslib.c $(LUA_DIR)/src/lstrlib.c $(LUA_DIR)/src/ltablib.c $(LUA_DIR)/src/lutf8lib.c $(LUA_DIR)/src/linit.c
LUA_OBJS := $(patsubst $(LUA_DIR)/src/%.c, $(BUILD_DIR)/$(LUA_DIR)/%.o, $(LUA_SRCS))

INC_DIRS += $(LUA_DIR)/src
BUILD_DIRS += $(BUILD_DIR)/$(LUA_DIR)

# ftplib
FTP_DIR := $(EXTERN_DIR)/ftplib-4.0-1
FTP_SRC := $(FTP_DIR)/src/ftplib.c
FTP_OBJ := $(BUILD_DIR)/$(FTP_DIR)/ftplib.o

INC_DIRS += $(FTP_DIR)/src
BUILD_DIRS += $(BUILD_DIR)/$(FTP_DIR)

# libmapfile
MAPFILE_DIR := $(EXTERN_DIR)/libmapfile
MAPFILE_SRC := $(MAPFILE_DIR)/mapfile.c
MAPFILE_OBJ := $(BUILD_DIR)/$(MAPFILE_DIR)/mapfile.o

INC_DIRS += $(MAPFILE_DIR)
BUILD_DIRS += $(BUILD_DIR)/$(MAPFILE_DIR)

# stb
INC_DIRS += $(EXTERN_DIR)/stb

CPPFLAGS := $(addprefix -I,$(INC_DIRS)) $(addprefix -D,$(DEFINES)) -MMD -MP
LIB_FLAGS := $(addprefix -L,$(LIB_DIRS)) $(addprefix -l,$(LIBS))

RC_SRC :=
RC_OBJ :=
ifdef MINGW
    RC_SRC += $(SRC_DIR)/$(RES_DIR)/resource.rc
    RC_OBJ += $(BUILD_DIR)/$(RES_DIR)/resource.o
endif

ifndef V
    Q := @
endif

all: $(BUILD_DIRS) $(APPLICATION)

$(BUILD_DIRS):
	@echo "MD $@"
	$(Q)mkdir -p $@

$(APPLICATION): $(OBJS) $(RES_OBJ) $(RC_OBJ) $(GLAD_OBJ) $(RE_OBJ) $(IGFD_OBJ) $(CIMGUI_OBJS) $(TRIANG_OBJ) $(LUA_OBJS) $(FTP_OBJ) $(MAPFILE_OBJ)
	@echo "LD $@"
	$(Q)$(LD) $(LDFLAGS) -o $@ $^ $(LIB_FLAGS)
ifeq ($(CONFIG),release)
	@echo "STRIP $@"
	$(Q)$(STRIP) $@
endif

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.c
	@echo "CC $<"
	$(Q)$(CC) $(CPPFLAGS) $(CCFLAGS) -c $< -o $@

$(RES_OBJ): $(RES_SRC) $(RESOURCES)
	@echo "CC $< (Resources)"
	$(Q)$(CC) $(CPPFLAGS) $(CCFLAGS) -I$(RES_PATH) -c $< -o $@ -fno-lto

$(RC_OBJ): $(RC_SRC)
	@echo "RES $<"
	$(Q)$(RES) $< $@

$(GLAD_OBJ): $(GLAD_SRC)
	@echo "CC $< (External GLAD)"
	$(Q)$(CC) $(EXTERN_FLAGS) -I$(GLAD_DIR)/include -c $< -o $@

$(RE_OBJ): $(RE_SRC)
	@echo "CC $< (External RE)"
	$(Q)$(CC) $(EXTERN_FLAGS) -c $< -o $@

$(IGFD_OBJ): $(IGFD_SRC)
	@echo "++ $< (External IGFD)"
	$(Q)$(CXX) $(EXTERN_FLAGS) -c $< -o $@ -I$(CIMGUI_DIR)/imgui -DUSE_PLACES_FEATURE -DUSE_PLACES_DEVICES -DUSE_PLACES_BOOKMARKS

$(BUILD_DIR)/$(CIMGUI_DIR)/%.o: $(CIMGUI_DIR)/%.cpp
	@echo "++ $< (External CImgui)"
	$(Q)$(CXX) $(EXTERN_FLAGS) -c $< -o $@ -I$(CIMGUI_DIR)/imgui $(SDL_INC) '-DIMGUI_IMPL_API=extern "C"'

$(TRIANG_OBJ): $(TRIANG_SRC)
	@echo "++ $< (External Triangulate)"
	$(Q)$(CXX) $(EXTERN_FLAGS) -c $< -o $@ -I$(EARCUT_INC)

$(BUILD_DIR)/$(LUA_DIR)/%.o: $(LUA_DIR)/src/%.c
	@echo "CC $< (External Lua)"
	$(Q)$(CC) $(EXTERN_FLAGS) -c $< -o $@ -DLUA_COMPAT_5_3 $(LUA_DEF)

$(FTP_OBJ): $(FTP_SRC)
	@echo "CC $< (External ftplib)"
	$(Q)$(CC) $(EXTERN_FLAGS) -c $< -o $@ -D_FILE_OFFSET_BITS=64 -DBUILDING_LIBRARY

$(MAPFILE_OBJ): $(MAPFILE_SRC)
	@echo "CC $< (External libmapfile)"
	$(Q)$(CC) $(EXTERN_FLAGS)  -c $< -o $@

.PHONY: clean purge echo
clean:
	@echo "RM $(BUILD_DIR)/"
	$(Q)rm -rf $(BUILD_DIR)
	@echo "RM $(APPLICATION)"
	$(Q)rm -f $(APPLICATION)

purge:
	@echo "RM build/"
	$(Q)rm -rf build/
	@echo "RM editor2.*"
	$(Q)rm -f editor2.*

echo:
	@echo "LIBS= $(LIBS)"
	@echo "INC_DIRS= $(INC_DIRS)"
	@echo "CCFLAGS= $(CCFLAGS)"
	@echo "LDFLAGS= $(LDFLAGS)"
	@echo "BUILD_DIR= $(BUILD_DIR)"
	@echo "SDL_INC= $(SDL_INC)"
	@echo "LD= $(LD)"
	@echo "LIB_FLAGS= $(LIB_FLAGS)"

-include $(OBJS:.o=.d)
