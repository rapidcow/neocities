site:
	@./bootstrap -q
	redo site/all

clean:
	@./bootstrap -q
	redo clean

test:
	prove t/*.t

.PHONY: site archive clean test
