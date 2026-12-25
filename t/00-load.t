#!perl
use Test::More tests => 1;
use Data::Dumper;
use RdKw::WwW::GenGenLib qw( load_vars );
my %D; eval { %D = load_vars(); 1; } or BAIL_OUT($@);
diag "Testing with ", Data::Dumper->new([\%D])->Terse(1)->Indent(0)->Useqq(1)->Dump;
ok 1;
