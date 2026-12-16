-include .env

.PHONY: check push

check:
	forge fmt
	forge build
	forge test

push: check
	git add .
	git commit -m "$(m)"
	git push

