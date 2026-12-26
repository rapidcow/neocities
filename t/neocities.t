#!perl
# t/neocities.t - Neocities.org policy check
use strict;
use warnings;
use Test::More;  # (deferred)

use RdKw::I18N::CodeSets;
use RdKw::WwW::GenGenLib qw(read_manifest);

use FindBin;
my ($cs, $mf);
BEGIN {
	$cs = RdKw::I18N::CodeSets->locale;
	require File::Spec->catfile($FindBin::Bin, split '/', 'lib/init.pl');
	init_io($cs);

	$mf = read_manifest(undef, 'MY/MANIFEST');
	plan tests => scalar $mf->needed;
}

sub strip
{
	chomp;
	s/\s+#.*$//;
}

sub lexcmp
{
	no locale;
	my ($a, $b) = @_;
	my @a = split '/', $a;
	my @b = split '/', $b;
	while (@a && @b) {
		my $c = (shift @a) cmp (shift @b);
		return $c if $c;
	}
	@a <=> @b;
}

# https://neocities.org/site_files/allowed_types
my %allowed = map { strip; (split /\t/)[0,1]; } split /^/, <<MIMEOK;
.apng	image/apng	# https://wiki.mozilla.org/APNG_Specification
.asc	text/plain
.atom	application/atom+xml
.avif
.bin	application/octet-stream
.cjs	text/javascript
.css	text/css
.csv	text/csv
.dae
.eot
.epub
.geojson
.gif	image/gif
.glb
.glsl
.gltf
.gpg	application/octet-stream
.htm	text/html
.html	text/html
.ico
.jpeg	image/jpeg
.jpg	image/jpeg
.js	text/javascript
.json	application/json
.jxl
.key
.kml
.knowl
.less
.manifest
.map
.markdown	text/markdown	# https://www.rfc-editor.org/info/rfc7763/
.md	text/markdown	# https://www.rfc-editor.org/info/rfc7763/
.mf
.mid	audio/midi
.midi	audio/midi
.mjs	text/javascript
.mtl
.obj
.opml
.osdx
.otf
.pdf	application/pdf
.pgp	application/octet-stream
.pls
.png	image/png
.py	text/plain
.rdf
.resolveHandle
.rss	application/rss+xml
.sass
.scss
.sf2
.svg	image/svg+xml
.text
.toml
.ts
.tsv
.ttf	font/ttf
.txt	text/plain
.webapp
.webmanifest
.webp
.woff	font/woff
.woff2	font/woff2
.xcf
.xml	application/xml
.xsl
.xslt
.yaml
.yml
MIMEOK

my $mimeok_regexp = '(?:'
. join('|', map { quotemeta } keys %allowed)
. ')\z';
my $mimeok = qr/$mimeok_regexp/;

for (sort { lexcmp($a, $b) } $mf->needed) {
	unless (ok /$mimeok/, 'mime ok') {
		next if /$mimeok/;
		my $dot = rindex($_, '.');
		my $PS4 = ' ' x 4;
		if ($dot == -1) {
			diag $cs->diag("${PS4}%#Q: missing file extension", $_);
		} else {
			diag $cs->diag("${PS4}%#Q: bad file extension: %#Q",
				$_, substr($_, $dot));
		}
	}
}
