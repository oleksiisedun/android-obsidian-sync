SCRIPTS := obsidian-sync setup.sh

.PHONY: check syntax lint fmt-check fmt

check: syntax lint fmt-check

syntax:
	@for f in $(SCRIPTS); do bash -n $$f || exit 1; done

lint:
	shellcheck $(SCRIPTS)

fmt-check:
	shfmt -d -i 2 $(SCRIPTS)

fmt:
	shfmt -w -i 2 $(SCRIPTS)
