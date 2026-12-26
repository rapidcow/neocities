#!perl
use Test::More tests => 1;
use Data::Dumper;
use RdKw::WwW::GenGenLib qw( load_vars );
my %r; eval { %D = load_vars('.', pick => [qw( b t/vnu )]); 1; } or BAIL_OUT($@);
diag "Testing with ", Data::Dumper->new([\%D])->Terse(1)->Indent(0)->Useqq(1)->Dump;
ok -f File::Spec->catfile(split '/', 'MY/var/t/vnu'), '-Dt.vnu@ exists';
