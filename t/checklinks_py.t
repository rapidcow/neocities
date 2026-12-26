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

my $cs = RdKw::I18N::CodeSets->locale;
my %D = load_vars('.', pick => [qw( bin/py3 )], nullable => 1);
defined $D{'bin/py3'} && length $D{'bin/py3'}
	or plan skip_all => "no python";
my $python = $cs->to_argv($D{'bin/py3'});
my $t = dirname(__FILE__);

# This prints nothing if all is well.
open my $fh, '-|', $python, File::Spec->catfile($t, 'lib', 'check_tap.py')
	or plan skip_all => "cannot run python: $!";
chomp (my $error = <$fh> // '');
close $fh;
$? == 0 && $error eq ''
	or plan skip_all => $error || "check_tap.py failed";

# The rest of the TAP is Python's.
my @cmd = ($python, File::Spec->catfile($t, 'checklinks.py'));
exec { $cmd[0] } @cmd or BAIL_OUT("exec: $!");
