sub init
{
	my $tb = Test::More->builder;
	binmode $tb->output, ':raw:encoding(' . $cs->encoding('stdout') . ')';
	binmode $tb->failure_output, ':raw:encoding(' . $cs->encoding('stderr') . ')';
}

