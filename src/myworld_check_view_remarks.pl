#!/usr/bin/perl -w

=head

This script helps you handle remarks associated with viewing.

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
# print only movies with directors ?
my($only_with_directors)=0;
# print progress reports ?
my($prog)=1;
# should we skip movies for which we already have an imdbid ?
my($skip_have_imdb)=0;
# should we check for indentity of directors and if so put the imdb ?
my($do_directors)=0;

# functions

sub my_menu {
	return MyUtils::show_menu(
		'd - set device',
		'l - set location',
		'a - add person',
		'r - delete the remark',
		'i - change the remark',
		'o - change the todo',
		'n - null the todo',
		'u - update view date to now',
		's - skip',
		'q - quit',
	);
}

sub print_sorted_hash {
	my($hash)=@_;
	my($rev_hash)={};
	while(my($key,$val)=each(%$hash)) {
		$rev_hash->{$val}=$key;
	}
	foreach my $key (sort(keys(%$rev_hash))) {
		my($val)=$rev_hash->{$key};
		print 'name is ['.$key.'], id is ['.$val.']'."\n";
	}
	return;
}

sub get_locations {
	my($dbh)=@_;
	my(%hash);
	my($sql)='SELECT id,name FROM TbLocation';
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		my($f_id)=$rowhashref->{'id'};
		my($f_name)=$rowhashref->{'name'};
		if($debug) {
			print 'f_id is ['.$f_id.']'."\n";
			print 'f_name is ['.$f_name.']'."\n";
			print 'f_name is ['.$f_name.']'."\n";
		}
		$hash{$f_id}=$f_name;
	}
	return \%hash;
}

sub get_devices {
	my($dbh)=@_;
	my(%hash);
	my($sql)='SELECT id,name FROM TbDevice';
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		my($f_id)=$rowhashref->{'id'};
		my($f_name)=$rowhashref->{'name'};
		if($debug) {
			print 'f_id is ['.$f_id.']'."\n";
			print 'f_name is ['.$f_name.']'."\n";
		}
		$hash{$f_id}=$f_name;
	}
	return \%hash;
}

sub friend_name {
	my($f_firstname,$f_surname,$f_remark)=@_;
	if(defined($f_firstname) && defined($f_surname)) {
		return $f_firstname.' '.$f_surname;
	}
	if(defined($f_firstname)) {
		return $f_firstname;
	}
	if(defined($f_surname)) {
		return $f_surname;
	}
	return $f_remark;
}

sub get_friends {
	my($dbh)=@_;
	my(%hashFriend);
	my($sql)='SELECT TbIdPerson.id,TbIdPerson.firstname,TbIdPerson.surname,TbIdPerson.remark FROM TbIdPerson,TbIdGrpPerson,TbIdGrp WHERE TbIdGrp.name=\'friends\' AND TbIdGrp.id=TbIdGrpPerson.groupId AND TbIdGrpPerson.personId=TbIdPerson.id';
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		my($f_id)=$rowhashref->{'id'};
		my($f_name)=friend_name($rowhashref->{'firstname'},$rowhashref->{'surname'},$rowhashref->{'remark'});
		if($debug) {
			print 'f_id is ['.$f_id.']'."\n";
			print 'f_name is ['.$f_name.']'."\n";
		}
		$hashFriend{$f_id}=$f_name;
	}
	return \%hashFriend;
}

sub show_view {
	my($view,$names)=@_;
	print 'f_id is ['.$view->{'id'}.']'."\n";
	print 'f_name is ['.$view->{'name'}.']'."\n";
	print 'f_remark is ['.$view->{'remark'}.']'."\n";
	print 'f_todo is ['.$view->{'todo'}.']'."\n";
	print 'f_locationId is ['.$view->{'locationId'}.'], '.$names->{'location'}->{$view->{'locationId'}}."\n";
	print 'f_deviceId is ['.$view->{'deviceId'}.'], '.$names->{'device'}->{$view->{'deviceId'}}."\n";
	return;
}

# do what the user chose in the menu
sub handle_choice {
	my($dbh,$res,$view,$names)=@_;
	my($f_id)=$view->{'id'};
	if($res eq 'd') {
		print_sorted_hash($names->{'device'});
		my($newid)=MyUtils::get_from_user('give me the device id: ');
		$dbh->do('UPDATE TbWkWorkView SET deviceId=? WHERE id=?',undef,$newid,$f_id);
		$dbh->commit();
		$view->{'deviceId'}=$newid;
	}
	if($res eq 'l') {
		print_sorted_hash($names->{'location'});
		my($newid)=MyUtils::get_from_user('give me the location id: ');
		$dbh->do('UPDATE TbWkWorkView SET locationId=? WHERE id=?',undef,$newid,$f_id);
		$dbh->commit();
		$view->{'locationId'}=$newid;
	}
	if($res eq 'a') {
		print_sorted_hash($names->{'friend'});
		my($newid)=MyUtils::get_from_user('give me the friend id: ');
		$dbh->do('INSERT TbWkWorkViewPerson (viewerId,viewId) VALUES(?,?)',undef,$newid,$f_id);
		$dbh->commit();
	}
	if($res eq 'r') {
		$dbh->do('UPDATE TbWkWorkView SET remark=NULL WHERE id=?',undef,$f_id);
		$dbh->commit();
	}
	if($res eq 'i') {
		my($newitem)=MyUtils::get_from_user('give me the new remark: ');
		$dbh->do('UPDATE TbWkWorkView SET remark=? WHERE id=?',undef,$newitem,$f_id);
		$dbh->commit();
	}
	if($res eq 'o') {
		my($newitem)=MyUtils::get_from_user('give me the new todo: ');
		$dbh->do('UPDATE TbWkWorkView SET todo=? WHERE id=?',undef,$newitem,$f_id);
		$dbh->commit();
	}
	if($res eq 'n') {
		$dbh->do('UPDATE TbWkWorkView SET todo=NULL WHERE id=?',undef,$f_id);
		$dbh->commit();
	}
	if($res eq 'u') {
		$dbh->do('UPDATE TbWkWorkView SET endViewDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->commit();
	}
	return;
}

# let the user handle one view
sub handle_view {
	my($dbh,$sth,$rowhashref,$names)=@_;
	my($view)={
		'id' => $rowhashref->{'id'},
		'name' => $rowhashref->{'name'},
		'remark' => $rowhashref->{'remark'},
		'todo' => $rowhashref->{'todo'},
		'locationId' => $rowhashref->{'locationId'},
		'deviceId' => $rowhashref->{'deviceId'},
	};
	if(!defined($view->{'remark'})) {
		$view->{'remark'}='NULL';
	}
	if(!defined($view->{'todo'})) {
		$view->{'todo'}='NULL';
	}
	show_view($view,$names);
	my($res);
	$res=my_menu();
	while($res ne 's') {
		if($debug) {
			print 'doing ['.$res.']'."\n";
		}
		if($res eq 'q') {
			$sth->finish();
			$dbh->disconnect();
			exit(1);
		}
		handle_choice($dbh,$res,$view,$names);
		show_view($view,$names);
		$res=my_menu();
	}
	return;
}

sub main {
	# connect to the database
	my($dbh)=MyUtils::db_connect();

	# lets create a hash of all locations,devices and friends...
	my($names)={
		'location' => get_locations($dbh),
		'device' => get_devices($dbh),
		'friend' => get_friends($dbh),
	};
	if($debug) {
		print 'got locations,devices,friends'."\n";
	}


	# select all movies
	my($sql)='SELECT TbWkWorkView.id,TbWkWork.name,TbWkWorkView.remark,TbWkWorkView.todo,TbWkWorkView.locationId,TbWkWorkView.deviceId FROM TbWkWork,TbWkWorkType,TbWkWorkView WHERE TbWkWorkView.remark IS NOT NULL AND TbWkWork.typeId=TbWkWorkType.id AND TbWkWorkType.name in (\'video movie\', \'video clip\') AND TbWkWorkView.workId=TbWkWork.id';
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		handle_view($dbh,$sth,$rowhashref,$names);
	}
	$dbh->disconnect();
	return;
}

# code

main();
