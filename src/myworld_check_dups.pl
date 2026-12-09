#!/usr/bin/perl -w

=head

This script checks and fixes problems having to do with same movie twice inside the same
database.

=cut

# uses

use strict;
use warnings;
use diagnostics;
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

croak('do not use this script, it is now deprecated');
