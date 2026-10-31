CC      ?= gcc
CFLAGS  ?= -O2 -pipe
CFLAGS  += -std=gnu11 -D_GNU_SOURCE -Wall -Wextra -Wno-unused-parameter
LDFLAGS ?= -s

SRC  = src/layouts.c src/detect.c src/config.c src/hypr.c src/inject.c src/daemon.c src/util.c
OBJ  = $(SRC:.c=.o)
DATA = data/en.dict data/ru.dict
WORDS_URL = https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018

PREFIX  ?= $(HOME)/.local
DATADIR ?= $(or $(XDG_DATA_HOME),$(HOME)/.local/share)/punto

all: punto $(DATA)

punto: $(OBJ) src/main.o
	$(CC) $(LDFLAGS) -o $@ $^

%.o: %.c src/punto.h
	$(CC) $(CFLAGS) -c -o $@ $<

data/%_50k.txt:
	@mkdir -p data
	curl -fsSL -o $@ $(WORDS_URL)/$*/$*_50k.txt

data/en.dict: data/en_50k.txt tools/build_dict.py tools/extra_en.txt
	python3 tools/build_dict.py en $< $@ --extra tools/extra_en.txt

data/ru.dict: data/ru_50k.txt tools/build_dict.py
	python3 tools/build_dict.py ru $< $@

tests/test_detect: tests/test_detect.c $(OBJ)
	$(CC) $(CFLAGS) -o $@ $^

test: tests/test_detect $(DATA)
	PUNTO_DATA=data XDG_CONFIG_HOME=/nonexistent ./tests/test_detect

install: all
	install -Dm755 punto $(PREFIX)/bin/punto
	install -Dm644 data/en.dict $(DATADIR)/en.dict
	install -Dm644 data/ru.dict $(DATADIR)/ru.dict
	install -Dm644 systemd/punto.service $(HOME)/.config/systemd/user/punto.service

clean:
	rm -f punto src/*.o tests/test_detect

.PHONY: all test install clean
