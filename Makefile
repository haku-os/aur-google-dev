PREFIX ?= /usr
DESTDIR ?=

.PHONY: install test check

install:
	install -Dm755 google-dev-setup "$(DESTDIR)$(PREFIX)/bin/google-dev-setup"
	install -Dm755 rf-android-backup "$(DESTDIR)$(PREFIX)/bin/rf-android-backup"

test:
	bash tests/test-google-dev-setup.sh
	bash tests/test-rf-android-backup.sh

check:
	bash -n google-dev-setup rf-android-backup tests/*.sh
	@if command -v shellcheck >/dev/null 2>&1; then \
		shellcheck google-dev-setup rf-android-backup tests/*.sh; \
	fi
