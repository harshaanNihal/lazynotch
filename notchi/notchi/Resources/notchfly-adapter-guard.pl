#!/usr/bin/perl
# lazyNotch adapter guard: usage: notchfly-adapter-guard.pl <parentPid> <script.pl> [args...]
# Runs `perl <script.pl> [args...]` and kills it as soon as the parent is gone, however it died.
# stdout/stderr are inherited, so the child's output flows straight to the app.
use strict;
use warnings;
use POSIX ();

my $ppid = shift @ARGV;
die "usage: $0 <parentPid> <script> [args...]\n" unless defined $ppid && $ppid =~ /^\d+$/ && @ARGV;

my $kid = fork();
die "fork: $!\n" unless defined $kid;
if ($kid == 0) {
    exec { $^X } $^X, @ARGV or POSIX::_exit(127);
}

sub reap { my $r = waitpid($kid, POSIX::WNOHANG()); return $r == $kid ? $? : undef; }
sub status { my $s = shift; return $s & 127 ? 128 + ($s & 127) : $s >> 8; }

my $term = 0;
$SIG{TERM} = $SIG{INT} = $SIG{HUP} = sub { $term = 1 };

while (1) {
    my $s = reap();
    exit status($s) if defined $s;
    last if $term || getppid() != $ppid || !kill(0, $ppid);
    select(undef, undef, undef, 0.5);
}

kill 'TERM', $kid;
for (1 .. 10) {
    my $s = reap();
    exit 0 if defined $s;
    select(undef, undef, undef, 0.1);
}
kill 'KILL', $kid;
waitpid($kid, 0);
exit 0;
