CC      := gcc
CFLAGS  := -Wall -Wextra -O2 -std=c11
TARGET  := bin/sysprobe
SRC     := src/sysprobe.c

.PHONY: all clean

all: $(TARGET)

$(TARGET): $(SRC)
	@mkdir -p bin
	$(CC) $(CFLAGS) $(SRC) -o $(TARGET)

clean:
	rm -rf bin
