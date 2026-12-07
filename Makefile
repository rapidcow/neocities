site:
	@./bootstrap -q
	redo site

clean:
	@./bootstrap -q
	redo clean

test:
	prove t/*.t

.PHONY: site archive clean test
