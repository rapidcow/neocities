site:
	@./bootstrap -q
	redo site/all

clean:
	@./bootstrap -q
	redo clean

view:
	@./bootstrap -q
	IFS= read -r A < MY/var/A && \
	IFS= read -r b < MY/var/b && \
	"$$A"/httpd.psgi -d "$$b" -p 8000

test:
	prove t/*.t

.PHONY: site clean view test
