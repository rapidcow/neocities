#!perl

use strict;
use warnings;
use Test::More;
use List::Util qw(any);
use RdKw::I18N::CodeSets;
use URI;
use RdKw::WwW::GenGenLib qw( load_opts read_manifest );
use RdKw::WwW::GenLib qw( parse_base );

my ($cs, $mf, @html);
BEGIN {
	$cs = RdKw::I18N::CodeSets->locale;
	$mf = read_manifest(undef, 'MY/MANIFEST');
	eval { require HTML::Parser; 1; }
		or plan skip_all => "missing HTML::Parser";
	plan tests => scalar(@html = grep { /\.html$/ } $mf->needed);
}

my $p = HTML::Parser->new(
	api_version     => 3,
	start_h         => [\&start_handler, "tagname,attr"],
	marked_sections => 1,
);

sub start_handler
{
	my ($tagname, $attr) = @_;
	my @problems;
CASE:	for ($tagname) {
		if ($_ eq 'a' || $_ eq 'link') {
			push @problems, examine_link($attr->{'href'});
			last CASE;
		}
		if ($_ eq 'img') {
			push @problems, examine_link($attr->{'src'});
			last CASE;
		}
	}
	@problems;
}

sub examine_link
{
	...
}
