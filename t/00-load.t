#!perl
use strict;
use warnings;
use Test::More tests => 9;

use Data::Dumper;
use File::Spec;
use RdKw::I18N::CodeSets;
use IPC::Open2;
use RdKw::WwW::GenGenLib qw( load_vars load_opts read_manifest );
use RdKw::WwW::GenLib qw( parse_base );

use FindBin;
BEGIN { require File::Spec->catfile($FindBin::Bin, split '/', 'lib/init.pl'); }
init_io( my $cs = RdKw::I18N::CodeSets->locale );

my (%D, %O);
ok eval {
	%D = load_vars('.', pick => [qw( b bin/vnu bin/py3 )]);
	1;
}, "load -Db -Dbin/vnu -Dbin/py3"
	or BAIL_OUT($@);
ok eval {
	%O = load_opts('.', pick => [qw( www/base_url www/site_url )]);
	parse_base(@O{qw( www/site_url www/base_url )});
	1;
}, "load -Owww.base_url -Owww.site_url"
	or BAIL_OUT($@);

my $mf;
ok eval {
	# siteconf's manifest should not depend on any state.
	$mf = read_manifest(undef, 'MY/MANIFEST');
	1;
}, "read MY/MANIFEST"
and ok eval {
	for ($mf->needed) {
		-e $cs->to_fs(File::Spec->catfile($D{b}, split '/'))
		or die $cs->diag("MY/MANIFEST: missing %Q\n", $_);
	}
	1;
}, 'manifest NEEDs ok'
	or BAIL_OUT($@);

ok -f File::Spec->catfile(split '/', 'MY/var/bin/vnu'), '-Dbin.vnu@ exists';

my @with;

SKIP: for ($D{'bin/vnu'}) {
	skip "no vnu", 2 unless length;
	my $exe = $cs->to_argv($_);
	my $null = File::Spec->devnull();
	my $pid = open2(my $fh, my $in, $exe, '--version');
	close $in;
	my $vnu_v = <$fh>;
	chomp $vnu_v if defined $vnu_v;
	close $fh;
	waitpid $pid, 0;
	is $?, 0, "vnu --version exit ok";
	isnt $vnu_v, undef, "vnu --version print ok"
		and push @with, "vnu $vnu_v";
}

SKIP: for ($D{'bin/py3'}) {
	skip "no python", 2 unless length;
	my $exe = $cs->to_argv($_);
	my $null = File::Spec->devnull();
	my $pid = open2(my $fh, my $in, $exe, '--version');  # also available as -V
	close $in;
	my $python_V = <$fh>;
	chomp $python_V if defined $python_V;
	close $fh;
	waitpid $pid, 0;
	is $?, 0, "python3 --version exit ok";
	isnt $python_V, undef, "python3 --version print ok"
		and push @with, "$python_V";
}

sub repr
{
	Data::Dumper->new(\@_)->Sortkeys(1)
	->Terse(1)->Indent(0)->Useqq(1)->Dump;
}

diag "Testing! with:";
diag "  \\\%D = ", repr(\%D);
diag "  \\\%O = ", repr(\%O);
diag "  $_" foreach @with;
