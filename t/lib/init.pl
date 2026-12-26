sub init_io
{
	my $cs = shift;
#	require Test::More;
	my $tb = Test::More->builder;
	binmode $tb->output, ':raw:encoding(' . $cs->encoding('stdout') . ')';
	binmode $tb->failure_output, ':raw:encoding(' . $cs->encoding('stderr') . ')';
}

1;
