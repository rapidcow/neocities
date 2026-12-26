#!perl
use strict;
use warnings;
use Test::More tests => 5;

use Data::Dumper;
use File::Spec;
use RdKw::I18N::CodeSets;
use IPC::Open2;
use List::Util qw(all);
use RdKw::WwW::GenGenLib qw( load_vars read_manifest );

my $cs = RdKw::I18N::CodeSets->locale;
my %D;
eval {
	%D = load_vars('.', pick => [qw( b t/vnu )]);
	1;
}
	or BAIL_OUT($@);
my $mf;
eval {
	# siteconf's manifest should not depend on any state.
	$mf = read_manifest(undef, 'MY/MANIFEST');
	1;
} && ok +(all { -e $cs->to_fs(File::Spec->catfile($D{b}, split '/')) }
	$mf->needed), 'manifest NEEDs ok'
	or BAIL_OUT($@);


ok exists($D{'t/vnu'}) && defined($D{'t/vnu'}), '$D{t/vnu} exists'
	or BAIL_OUT();
ok -f File::Spec->catfile(split '/', 'MY/var/t/vnu'), '-Dt.vnu@ exists';

my $vnu = $cs->to_argv($D{'t/vnu'});
my $null = File::Spec->devnull();
my $pid = open2(my $fh, my $in, $vnu, '--version');
close $in;
my $vnu_v = <$fh>;
chomp $vnu_v if defined $vnu_v;
close $fh;
waitpid $pid, 0;
is $?, 0, "vnu --version exit ok";
isnt $vnu_v, undef, "vnu --version print ok";

my $vnu_vs = defined $vnu_v ? $vnu_v : "???";
diag "Testing with ", Data::Dumper->new([\%D])->Sortkeys(1)
	->Terse(1)->Indent(0)->Useqq(1)->Dump,
	", vnu version $vnu_vs";
