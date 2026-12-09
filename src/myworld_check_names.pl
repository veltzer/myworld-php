#!/usr/bin/perl -w

=head

This script checks the names of the movies that have imdbs.

=cut

use strict;
use warnings;
use diagnostics;
#use MP3::Info qw();
#use Video::Info qw();
#use File::Glob ':glob';
use IMDB::Film qw();
use Carp qw(croak);
use DBI;
use MyImdb qw();
use MyUtils qw();

# parameters

# print debug messages ?
my($debug)=0;
# print progress messages ?
my($prog)=1;

# code

croak('do not run this script, it is deprecated...');
