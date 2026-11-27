CC := gcc
CPPFLAGS := -Iinclude -MMD -MP
CFLAGS := -Wall -Wextra
DEBUG_FLAGS := -g -O0
RELEASE_FLAGS := -O3 -march=native -DNDEBUG

SRC_DIR := src
BUILD_DIR := build
BIN_DIR := bin

TARGET := $(BIN_DIR)/femto
SOURCES := $(wildcard $(SRC_DIR)/*.c)

DEBUG_OBJS := $(patsubst $(SRC_DIR)/%.c,$(BUILD_DIR)/debug/%.o,$(SOURCES))
RELEASE_OBJS := $(patsubst $(SRC_DIR)/%.c,$(BUILD_DIR)/release/%.o,$(SOURCES))
DEPS := $(DEBUG_OBJS:.o=.d) $(RELEASE_OBJS:.o=.d)

.PHONY: debug release run clean

debug: $(DEBUG_OBJS) | $(BIN_DIR)
	$(CC) $(CFLAGS) $(DEBUG_FLAGS) $^ -o $(TARGET)

release: $(RELEASE_OBJS) | $(BIN_DIR)
	$(CC) $(CFLAGS) $(RELEASE_FLAGS) $^ -o $(TARGET)

run: debug
	$(TARGET) $(if $(ROM),"$(ROM)")

$(BUILD_DIR)/debug/%.o: $(SRC_DIR)/%.c | $(BUILD_DIR)/debug
	$(CC) $(CPPFLAGS) $(CFLAGS) $(DEBUG_FLAGS) -c $< -o $@

$(BUILD_DIR)/release/%.o: $(SRC_DIR)/%.c | $(BUILD_DIR)/release
	$(CC) $(CPPFLAGS) $(CFLAGS) $(RELEASE_FLAGS) -c $< -o $@

$(BIN_DIR) $(BUILD_DIR)/debug $(BUILD_DIR)/release:
	mkdir -p $@

clean:
	rm -rf $(BUILD_DIR) $(BIN_DIR)

-include $(DEPS)