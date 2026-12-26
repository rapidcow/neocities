#!perl
# t/checklinks_py.t - link check with Python
# (an alternative to t/checklinks.t; see t/checklinks.py)

use 5.010;
use strict;
use warnings;
use Test::More;
use File::Basename qw( dirname );
use File::Spec;
use RdKw::I18N::CodeSets;
use RdKw::WwW::GenGenLib qw( load_vars );

use FindBin;
BEGIN { require File::Spec->catfile($FindBin::Bin, split '/', 'lib/init.pl'); }
init_io( my $cs = RdKw::I18N::CodeSets->locale );

my %D = load_vars('.', pick => [qw( bin/py3 )], nullable => 1);
defined $D{'bin/py3'} && length $D{'bin/py3'}
	or plan skip_all => "no python";
my $python = $cs->to_argv($D{'bin/py3'});
my $t = dirname(__FILE__);

# This prints nothing if all is well.
open my $fh, '-|', $python, File::Spec->catfile($t, 'lib', 'check_tap.py')
	or die $cs->diag("cannot run python: %m\n");
chomp (my $oops = <$fh> // '');
close $fh;
if ($? == 0) {
	plan skip_all => $oops if $oops ne '';
} else {
	die "cannot run python (wstat $?"
	. ($? >> 8 ? " estat " . ($? >> 8) : "")
	. ($? & 127 ? " signal " . ($? & 127) : "")
	. ($? & 128 ? 'YES' : 'NO')
	. "\n";
}

# The rest of the TAP is Python's.
my @cmd = ($python, File::Spec->catfile($t, 'checklinks.py'));
exec { $cmd[0] } @cmd;
die $cs->diag("exec: %m\n");
