#!perl
# t/checklinks.t - check our own links in the built pages
# (t/checklinks.py is the same check, written independently in Python.)

use 5.010;
use strict;
use warnings;
use Test::More;  # (deferred)
use Digest::SHA;
use File::Spec;
use RdKw::I18N::CodeSets;
use URI;
use URI::Escape qw( uri_escape_utf8 );
use RdKw::WwW::GenGenLib qw( load_vars load_opts read_manifest );
use RdKw::WwW::GenLib qw( parse_base file2uri uri2file );

my ($cs, $mf, @html);
BEGIN {
	$cs = RdKw::I18N::CodeSets->locale;
	$mf = read_manifest(undef, 'MY/MANIFEST');
	eval { require HTML::Parser; 1; }
		or plan skip_all => "missing HTML::Parser";
	plan tests => scalar(@html = grep { /\.html$/ } $mf->needed)
		+ 1;  # monolithic (see the end)
}

# Test::More has its own copies of STDOUT and STDERR
{
	my $tb = Test::More->builder;
	binmode $tb->output, ':encoding(' . $cs->encoding('stdout') . ')';
	binmode $tb->failure_output, ':encoding(' . $cs->encoding('stderr') . ')';
}

my %D = load_vars('.', pick => [qw( b )]);
my %O = load_opts('.', pick => [qw( www/site_url www/base_url )]);
parse_base(my $SITE = $O{'www/site_url'}, my $BASE = $O{'www/base_url'});

# Same condition as rewrite() in render: only a web server
# can find about.html from "about", and index.html from "."
my $rewrites = $SITE =~ m{^https?://}i;

# Which attribute has the link
my %LINK = (
	(map { $_ => 'href' } qw( a area link )),
	(map { $_ => 'src' } qw( audio embed iframe img script source track video )),
	object => 'data',
);

my @links;  # of the page being parsed
my $p = HTML::Parser->new(
	api_version     => 3,
	start_h         => [\&start_handler, "tagname,attr,line"],
	marked_sections => 1,
	boolean_attribute_value => '',
);

sub start_handler
{
	my ($tagname, $attr, $line) = @_;
	my $name = $LINK{$tagname} or return;
	defined (my $href = $attr->{$name}) or return;
	push @links, { href => $href, line => $line,
		canonical => $tagname eq 'link' && scalar(
			($attr->{rel} // '') =~ /(?:\A|\s)canonical(?:\s|\z)/i) };
}

sub starts_with { index($_[0], $_[1]) == 0 }

sub has_scheme { $_[0] =~ /\A[A-Za-z][A-Za-z0-9+.-]*:/ }

# (path, query): path is undivided, i.e. with whatever is before it
sub split_link
{
	my ($href) = @_;
	$href =~ s/#.*//s;
	split /\?/, $href, 2;
}

# The path that a link leads to, from the root of the origin
sub resolve
{
	my ($path, $page) = @_;
	# An excess of ".." stays at the root, like in browsers
	local $URI::ABS_REMOTE_LEADING_DOTS = 1;
	# IRI => URI
	$path = uri_escape_utf8($path, '^\x00-\x7f');
	URI->new_abs($path, "http://localhost$BASE" . file2uri($page))->path;
}

sub built { $cs->to_fs(File::Spec->catfile($D{b}, split '/', $_[0])) }

# The ?v= of a file; see version() in render
sub version
{
	my $dgst = Digest::SHA->new(1)->addfile($_[0], 'b')->b64digest;
	$dgst =~ tr!+/=!-_.!;
	$dgst;
}

# What is irregular about a path: relative to $page if given,
# or else below base_url
sub irregular
{
	my ($path, $page) = @_;
	return if $path eq '';
	my @seg = split '/', $path, -1;
	my @problems;

	if (defined $page) {
		return if $path eq '.';
		my $ups = 0;
		++$ups, shift @seg while @seg && $seg[0] eq '..';
		my $depth = ($BASE . file2uri($page)) =~ tr!/!! - 1;
		push @problems, '".." from the root directory' if $ups > $depth;
		return @problems unless @seg;
		# ./a:b is not redundant: a:b would have a scheme
		shift @seg if !$ups && @seg > 1
			&& $seg[0] eq '.' && $seg[1] =~ /:/;
	}

	# One trailing slash is fine after a name
	pop @seg if @seg > 1 && $seg[-1] eq '' && $seg[-2] !~ /\A\.{0,2}\z/;
	push @problems, 'redundant slash' if grep { $_ eq '' } @seg;
	push @problems, 'redundant "."' if grep { $_ eq '.' } @seg;
	push @problems, 'redundant ".."' if grep { $_ eq '..' } @seg;
	@problems;
}

sub examine_link
{
	my ($link, $page) = @_;
	my ($path, $query) = split_link($link->{href});
	$path //= '';
	my @problems;

	if ($link->{canonical} && !starts_with($path, $SITE . $BASE)) {
		return "canonical link not under $SITE$BASE";
	}

	# Is it ours?
	if (has_scheme($path)) {
		starts_with($path, $SITE . $BASE) or return;
		$path = substr $path, length $SITE;
		@problems = irregular(substr $path, length $BASE);
	} elsif ($path =~ m!\A//!) {
		# The next segment is a host name to browsers!  Most
		# likely base_url was prepended to a leading slash.
		return 'redundant slash (or missing scheme)';
	} elsif ($path =~ m!\A/!) {
		starts_with($path, $BASE) or return;
		@problems = irregular(substr $path, length $BASE);
	} else {
		@problems = irregular($path, $page);
	}
	return @problems if @problems;

	my $self = $path eq '';
	$path = resolve($path, $page);
	starts_with($path, $BASE) or return;
	$path = substr $path, length $BASE;

	# Static or not is up to ?v= alone
	my @v = map { /\Av(?:=(.*))?\z/s ? $1 // '' : () }
		split /&/, $query // '';
	return 'more than one ?v=' if @v > 1;
	return if $self && !@v;

	my $is_dir = $path =~ m!(?:\A|/)\z!;
	my $file = eval { uri2file('./' . $path) };
	defined $file or return $cs->diag('not a file name: %Q', $path);

	if (@v) {
		return 'directory with a ?v=' if $is_dir;
		-f built($file) or return 'no such file';
		my $want = version(built($file));
		return $v[0] eq $want ? () : "stale ?v= (should be $want)";
	}

	unless ($rewrites) {
		return 'directory, but no web server to find its index' if $is_dir;
		return -f built($file) ? () : 'no such file';
	}

	if ($is_dir) {
		return -f built("$file/index.html") ? () : 'no index.html there';
	}
	return '.html not stripped' if $path =~ /\.html\z/i;
	return '"index" not stripped' if $path =~ m!(?:\A|/)index\z!;
	return if -f built("$file.html");
	return 'missing ?v= (it is a file)' if -f built($file);
	return 'missing trailing slash' if -f built("$file/index.html");
	'no such page';
}

my %links;  # page => links
for my $page (@html) {
	@links = ();
	my @problems;
	if (open my $fh, '<:encoding(UTF-8)', built($page)) {
		$p->parse_file($fh);
		close $fh;
		$links{$page} = [@links];
		for my $link (@links) {
			push @problems, map { $cs->diag("    line %d: %Q: %s",
				$link->{line}, $link->{href}, $_) }
				examine_link($link, $page);
		}
	} else {
		push @problems, $cs->diag("    cannot open: %m");
	}
	ok !@problems, "links in $page" or diag join "\n", @problems;
}

# Site policy: we are monolithic, so a link without a site_url stays
# within base_url.  (With base_url=/ this cannot fail.  Configure
# another build with, say, -Owww.base_url=/not/root/ to make use of it.)
# If that is no longer true, delete from here, and the "+ 1" in the plan.
{
	my @outside;
	for my $page (@html) {
		for my $link (@{ $links{$page} || [] }) {
			my $path = (split_link($link->{href}))[0] // '';
			next if has_scheme($path) || $path =~ m!\A//!;
			push @outside, $cs->diag("    %Q line %d: %Q",
				$page, $link->{line}, $link->{href})
				unless starts_with(resolve($path, $page), $BASE);
		}
	}
	ok !@outside, "no links outside $BASE" or diag join "\n", @outside;
}
