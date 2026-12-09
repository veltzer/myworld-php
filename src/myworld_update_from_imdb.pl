#!/usr/bin/perl -w

=head

for movies:
===========
- uses IMDB::Film to get the films duration.
- check that the name of the work is identical to the imdb name.

TODO:
- add command line usage that enabled to select whether this runs:
	- for all movies.
	- for all movies without length.
	- just shows how many movies don't have length.

=cut

# uses

use strict;
use warnings;
use diagnostics;
use IMDB::Film qw();
use Carp qw(croak);
use DBI qw();
use MyImdb qw();
use MyUtils qw();

# parameters

# print debug messages ?
my($debug)=0;
# print progress while working ?
my($prog)=1;
# print stats at the end ?
my($stats)=1;
# is a human watching ?
my($attended)=1;
# check title ?
my($do_check_title)=1;
# do lengths ?
my($do_duration)=1;
# do aliases ?
my($do_aliases)=1;

# functions

# lets create a hash of all movie imdbids...
sub get_external_hash {
	my($dbh)=@_;
	my(%external_hash);
	my($id_sql)='SELECT externalCode,workId FROM TbWkWorkExternal';
	my($sth)=$dbh->prepare($id_sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		my($f_workId)=$rowhashref->{'workId'};
		my($f_externalCode)=$rowhashref->{'externalCode'};
		$external_hash{$f_workId}=$f_externalCode;
	}
	return \%external_hash;
}

sub check_title {
	my($dbh,$imdbObj,$f_id,$f_name,$imdb_id)=@_;
	my($title)=$imdbObj->title();
	if($title eq $f_name) {
		$dbh->do('UPDATE TbWkWork SET nameCheckedDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->commit();
		print 'updated movie name check time...'."\n";
		return;
	}
	# old behaviour
	#die('title is ['.$title.'], name is ['.$f_name.']');
	print 'f_id is ['.$f_id.']'."\n";
	print 'f_name is ['.$f_name.']'."\n";
	print 'title is ['.$title.']'."\n";
	print 'imdb_id is ['.$imdb_id.']'."\n";
	if(!$attended) {
		return;
	}
	if(MyUtils::show_yes_no_dialog('replace movie name(y/n)? ')) {
		$dbh->do('UPDATE TbWkWork SET name=? WHERE id=?',undef,$title,$f_id);
		$dbh->do('UPDATE TbWkWork SET nameCheckedDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->commit();
		print 'updated movie name...'."\n";
	}
	return;
}

sub store_duration {
	my($dbh,$f_id,$duration)=@_;
	print 'duration is ['.$duration.']...'."\n";
	# 60 min (13 episodes)
	if($duration=~/^\d+[ ]min[ ]\(\d+[ ]episodes\)$/x) {
		my($data_min,$data_episodes)=($duration=~/^(\d+)[ ]min[ ]\((\d+)[ ]episodes\)$/x);
		my($stat_secs)=$data_min*60*$data_episodes;
		$dbh->do('UPDATE TbWkWork SET length=? WHERE id=?',undef,$stat_secs,$f_id);
		$dbh->do('UPDATE TbWkWork SET updatedLengthDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->do('UPDATE TbWkWork SET chapters=? WHERE id=?',undef,$data_episodes,$f_id);
		print 'updated movie duration to ['.$stat_secs.'], ['.$data_episodes.'] chapters...'."\n";
		$dbh->commit();
		return;
	}
	if($duration!~/^(?:.*\:[ ])?\d+[ ]min/x) {
		croak('duration has a weird value ['.$duration.']');
	}
	my($country,$stat_secs)=($duration=~/^(.*\:[ ])?(\d+)[ ]min/x);
	$stat_secs*=60;
	if($debug) {
		print 'found secs='.$stat_secs."\n";
	}
	$dbh->do('UPDATE TbWkWork SET length=? WHERE id=?',undef,$stat_secs,$f_id);
	$dbh->do('UPDATE TbWkWork SET updatedLengthDate=NOW() WHERE id=?',undef,$f_id);
	$dbh->commit();
	print 'updated movie duration to ['.$stat_secs.']...'."\n";
	return;
}

sub update_duration {
	my($dbh,$imdbObj,$f_id)=@_;
	my($duration);
	$duration=$imdbObj->duration();
	if(!defined($duration)) {
		$dbh->do('UPDATE TbWkWork SET updatedLengthDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->commit();
		print 'movie had no duration, updated anyway...'."\n";
		return;
	}
	store_duration($dbh,$f_id,$duration);
	return;
}

sub update_aliases {
	my($dbh,$imdbObj,$f_id)=@_;
	$dbh->do('DELETE FROM TbWkWorkAlias WHERE workId=?',undef,$f_id);
	my($also_known_as)=$imdbObj->also_known_as();
	my($num_aliases)=$#$also_known_as+1;
	for(my($i)=0;$i<$num_aliases;$i++) {
		my($name)=$also_known_as->[$i];
		# the ne '' below is to get over imdb bugs...
		if($name ne '') {
			$dbh->do('INSERT INTO TbWkWorkAlias (workId,name) values(?,?)',undef,$f_id,$name);
		}
	}
	$dbh->do('UPDATE TbWkWork SET updatedAliasesDate=NOW() WHERE id=?',undef,$f_id);
	$dbh->commit();
	print 'updated movie with ['.$num_aliases.'] aliases...'."\n";
	return;
}

# update one work which has an imdbid, returns 1 if imdb had its data
sub update_from_imdb {
	my($dbh,$f_id,$f_name,$imdb_id)=@_;
	# check if it's a 'could not find' imdbid...
	if($debug) {
		print 'imdb_id is '.$imdb_id."\n";
	}
	if($prog) {
		print 'doing ['.$f_name.'], ['.$f_id.']'."\n";
	}
	#my($imdbObj)=new IMDB::Film(crit => $imdb_id, debug=>1);
	my($imdbObj)=IMDB::Film->new(crit => $imdb_id);
	if(!$imdbObj->status) {
		print 'Could not get imdb data for imdb ['.$imdb_id.'], with error ['.$imdbObj->error.']'."\n";
		return 0;
	}
	if($do_check_title) {
		check_title($dbh,$imdbObj,$f_id,$f_name,$imdb_id);
	}
	if($do_duration) {
		update_duration($dbh,$imdbObj,$f_id);
	}
	if($do_aliases) {
		update_aliases($dbh,$imdbObj,$f_id);
	}
	return 1;
}

# handle one work, returns (problem, updated): problem is 1 if the work
# has no imdbid, updated is 1 if it was updated from imdb
sub handle_work {
	my($dbh,$external_hash,$rowhashref)=@_;
	my($f_id)=$rowhashref->{'id'};
	my($f_name)=$rowhashref->{'name'};
	# find the imdbid of the movie
	if(defined($external_hash->{$f_id})) {
		return (0,update_from_imdb($dbh,$f_id,$f_name,$external_hash->{$f_id}));
	}
	if($prog) {
		if(defined($f_name)) {
			print '['.$f_name.'], ['.$f_id.'] has no imdbid'."\n";
		} else {
			print 'NULL movie name with no imdbid'."\n";
		}
	}
	return (1,0);
}

sub main {
	my($dbh)=MyUtils::db_connect();

	# the sql statement to get works that we need to work on...
	my($sql);

	# this is for all works that this script knows how to handle which have not been updated (getting all as above will NOT work...)
	my($sql_not_updated)='SELECT TbWkWork.id,TbWkWork.name FROM TbWkWork,TbWkWorkType WHERE TbWkWork.typeId=TbWkWorkType.id AND TbWkWorkType.name IN (\'video movie\') AND (updatedLengthDate IS NULL OR updatedAliasesDate IS NULL OR nameCheckedDate IS NULL)';

	# this is for all works that do not have length
	my($sql_no_length)='SELECT TbWkWork.id,TbWkWork.name FROM TbWkWork,TbWkWorkType WHERE TbWkWork.typeId=TbWkWorkType.id AND TbWkWorkType.name in (\'video movie\') AND ( length IS NULL )';

	# this is for all works (even those that were updated)...
	my($sql_all)='SELECT TbWkWork.id,TbWkWork.name FROM TbWkWork,TbWkWorkType WHERE TbWkWork.typeId=TbWkWorkType.id AND TbWkWorkType.name in (\'audio book\',\'audio course\',\'audio lecture\',\'audio show\',\'video course\',\'video movie\')';

	# this is the default
	$sql=$sql_not_updated;
	#$sql=$sql_all;
	#$sql=$sql_no_length;

	if($debug) {
		print 'sql is ['.$sql.']'."\n";
	}
	my($external_hash)=get_external_hash($dbh);
	my($counter)=0;
	my($prob)=0;
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		my($problem,$updated)=handle_work($dbh,$external_hash,$rowhashref);
		$prob+=$problem;
		$counter+=$updated;
	}
	$dbh->disconnect();

	if($stats) {
		print 'updated ['.$counter.'] works from imdb...'."\n";
		print 'enountered ['.$prob.'] problems...'."\n";
	}
	return;
}

# code

main();
