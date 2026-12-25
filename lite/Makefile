.PHONY: site clean
uripwd=	perl -MCwd -mURI::file -mFile::Spec::Functions=catdir -wle 'print URI::file->new(catdir(cwd, q(build))) . q(/)'

site:
	@../configure -q -DA=.. -DB=lite -Db=build -Owww -Owww.site_url=$$(${uripwd}) -Owww.base_url=
	@siteconf -gGredo -tsite=site/all -Sclean=clean
	redo site/all

clean:
	@../bootstrap -q
	@siteconf -gGredo -tsite=site/all -Sclean=clean
	redo clean
