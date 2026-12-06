SHELL := /bin/sh
.DEFAULT_GOAL := help

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
# На Arch обходим code-flags.conf: он может переопределить переданный путь.
CODE ?= $(if $(wildcard /usr/share/code/bin/code),/usr/share/code/bin/code,code)
USER_DATA_DIR ?= $(ROOT)/data
EXTENSIONS_DIR ?= $(HOME)/.vscode/extensions
EXTENSIONS_FILE ?= $(ROOT)/extensions.txt
# Локально оставляем, но не включаем в переносимый набор при экспорте.
EXPORT_EXCLUDE ?= anthropic.claude-code

# Используем одну папку данных при запуске, экспорте и установке.
CODE_ARGS = --user-data-dir "$(USER_DATA_DIR)" --extensions-dir "$(EXTENSIONS_DIR)"
EXTENSION_IDS = awk 'NF && $$1 !~ /^\#/ && $$0 !~ /\# *@local([[:space:]]|$$)/ {print $$1}' "$(EXTENSIONS_FILE)"

.PHONY: help install start extensions-install extensions-export check

help: ## 📖 Показать команды
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %-22s %s\n", $$1, $$2}' "$(ROOT)/Makefile"

install: extensions-install ## 🚀 Настроить расширения с нуля и проверить результат
	@$(MAKE) --no-print-directory -f "$(ROOT)/Makefile" check
	@printf '\nГотово. Запуск с настройками репозитория: make start\n'

start: ## ▶️ Открыть VS Code с настройками репозитория
	@"$(CODE)" $(CODE_ARGS)

extensions-install: ## 📦 Установить недостающие расширения
	@set -eu; \
	installed=$$(mktemp); \
	trap 'rm -f "$$installed"' EXIT HUP INT TERM; \
	"$(CODE)" $(CODE_ARGS) --list-extensions > "$$installed"; \
	ids=$$($(EXTENSION_IDS)); \
	failed=0; \
	for extension in $$ids; do \
		if grep -Fqx "$$extension" "$$installed"; then \
			printf 'Уже установлено: %s\n' "$$extension"; \
		elif ! "$(CODE)" $(CODE_ARGS) --install-extension "$$extension"; then \
			printf 'Не удалось установить: %s\n' "$$extension" >&2; \
			failed=1; \
		fi; \
	done; \
	printf '\nЗаписи @local пропущены: они устанавливаются отдельно.\n'; \
	exit "$$failed"

extensions-export: ## 💾 Сохранить текущие расширения, сохранив группы и описания
	@set -eu; \
	installed=$$(mktemp); \
	output=$$(mktemp "$(EXTENSIONS_FILE).tmp.XXXXXX"); \
	trap 'rm -f "$$installed" "$$output"' EXIT HUP INT TERM; \
	"$(CODE)" $(CODE_ARGS) --list-extensions > "$$installed"; \
	LC_ALL=C sort -u "$$installed" -o "$$installed"; \
	awk -v installed_file="$$installed" -v excluded="$(EXPORT_EXCLUDE)" -f "$(ROOT)/scripts/export-extensions.awk" "$(EXTENSIONS_FILE)" > "$$output"; \
	mv "$$output" "$(EXTENSIONS_FILE)"; \
	printf 'Список обновлён: %s\nПроверь изменения: git diff -- extensions.txt\n' "$(EXTENSIONS_FILE)"

check: ## 🔎 Проверить наличие расширений из списка
	@set -eu; \
	installed=$$(mktemp); \
	trap 'rm -f "$$installed"' EXIT HUP INT TERM; \
	"$(CODE)" $(CODE_ARGS) --list-extensions > "$$installed"; \
	ids=$$($(EXTENSION_IDS)); \
	missing=0; \
	for extension in $$ids; do \
		if ! grep -Fqx "$$extension" "$$installed"; then \
			printf 'Не установлено: %s\n' "$$extension" >&2; \
			missing=1; \
		fi; \
	done; \
	if [ "$$missing" -eq 0 ]; then printf 'Все расширения Marketplace из списка установлены.\n'; fi; \
	exit "$$missing"
