#!perl
# t/validate.t - HTML and CSS validation with vnu
#
# vnu takes any number of files, and starting Java is the slow part.
# So run it once for all files, and sort the messages by file here.

use 5.010;
use strict;
use warnings;
use Test::More;  # (deferred)
use Cwd qw( abs_path );
use File::Spec;
use JSON::PP;
use RdKw::I18N::CodeSets;
use RdKw::WwW::GenGenLib qw( load_vars read_manifest );
use URI;

my $cs = RdKw::I18N::CodeSets->locale;
# Test::More has its own copies of STDOUT and STDERR
{
	my $tb = Test::More->builder;
	binmode $tb->output, ':raw:encoding(' . $cs->encoding('stdout') . ')';
	binmode $tb->failure_output, ':raw:encoding(' . $cs->encoding('stderr') . ')';
}

my %D = load_vars('.', pick => [qw( b bin/vnu )], nullable => ['bin/vnu']);
defined $D{'bin/vnu'} && length $D{'bin/vnu'}
	or plan skip_all => "no vnu";

my @files = grep { /\.(?:html|css)\z/ }
	read_manifest(undef, 'MY/MANIFEST')->needed;
plan tests => 1 + @files;

# Absolute paths, so that the URLs in the output can be mapped back
my (%name, @path);
for (@files) {
	my $path = $cs->to_fs(File::Spec->catfile($D{b}, split '/'));
	-f $path or BAIL_OUT($cs->diag("%Q: not built", $_));
	push @path, $path = abs_path($path);
	$name{$path} = $_;
}

# Exit status 1 is for errors in any document, so it says nothing
# more than the messages do.  Without --also-check-css, vnu would
# parse a .css as HTML.
my $json = do {
	open my $fh, '-|', $cs->to_argv($D{'bin/vnu'}),
		qw( --stdout --format json --also-check-css ), @path
		or BAIL_OUT("cannot run vnu: $!");
	local $/;
	<$fh>;
};
my $out = eval { decode_json($json // '') };

my (%messages, @stray);
for my $m (@{ $out->{messages} || [] }) {
	my $path = defined $m->{url} ? eval { URI->new($m->{url})->file } : undef;
	my $name = defined $path ? $name{$path} : undef;
	if (defined $name) {
		push @{ $messages{$name} }, $m;
	} else {
		push @stray, $m;
	}
}

sub show
{
	my ($m) = @_;
	$cs->diag("    line %s: %s: %s", $m->{lastLine} // '?',
		$m->{subType} // $m->{type}, $m->{message} // '?');
}

# A message about no file in particular is vnu itself in trouble.
ok ref $out->{messages} && !@stray, 'vnu ran ok'
	or diag $out ? join "\n", map { show($_) } @stray : "bad JSON: $@";

for my $name (@files) {
	my @m = @{ $messages{$name} || [] };
	# "error" or "non-document-error"; warnings are of type "info"
	my @errors = grep { $_->{type} ne 'info' } @m;
	ok !@errors, "$name is valid" or diag join "\n", map { show($_) } @errors;
	# prove -v shows these
	note show($_) for grep { $_->{type} eq 'info' } @m;
}
