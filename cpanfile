# cpanfile - package dependencies for cpanm, Carmel, etc.
requires 'Template';
requires 'HTML::Tiny';
requires 'HTML::FromANSI::Tiny';

feature +('httpd', "Httpd.psgi deps") => sub {
	requires 'Crypt::PRNG';
	requires 'MIME::Types';
	requires 'Plack::App::Directory';
	requires 'Plack::MIME';
	requires 'Plack::Util';
};
