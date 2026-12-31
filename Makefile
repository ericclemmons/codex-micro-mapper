APP := .build/Codex Micro Mapper.app

.PHONY: app release test t3-keys clean

app:
	blood/build.sh

test:
	blood/build.sh test
	node model/micro/scenes.ts
	node model/micro/orders.ts
	node model/micro/wrong.ts
	node model/micro/prove.ts
	node_modules/.bin/tsc -p .

release:
	@if [ -z "$(CODESIGN_IDENTITY)" ]; then \
		echo "CODESIGN_IDENTITY is required for a release build"; \
		exit 1; \
	fi
	$(MAKE) clean
	CODESIGN_IDENTITY="$(CODESIGN_IDENTITY)" blood/build.sh

# Prints which live T3 Code thread each agent key shows. No device needed.
t3-keys: app
	"$(APP)/Contents/MacOS/Codex Micro Mapper" --t3-keys

clean:
	rm -rf .build
