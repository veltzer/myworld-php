#!/usr/bin/perl -w

=head

This script helps you handle todos associated with viewing.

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
		'r - delete the todo (set it to NULL)',
		'i - change the todo',
		'u - update view date to now',
		'x - delete movie entirely (DANGEROUS)',
		'q - quit',
	);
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
	print 'f_movie_id is ['.$view->{'movie_id'}.']'."\n";
	print 'f_todo is ['.$view->{'todo'}.']'."\n";
	print 'f_locationId is ['.$view->{'locationId'}.'], '.$names->{'location'}->{$view->{'locationId'}}."\n";
	print 'f_deviceId is ['.$view->{'deviceId'}.'], '.$names->{'device'}->{$view->{'deviceId'}}."\n";
	return;
}

sub print_hash {
	my($hash)=@_;
	while(my($key,$val)=each(%$hash)) {
		print 'id is ['.$key.'], name is ['.$val.']'."\n";
	}
	return;
}

# do what the user chose in the menu, returns whether to show the view and the menu again
sub handle_choice {
	my($dbh,$res,$view,$names)=@_;
	my($f_id)=$view->{'id'};
	if($res eq 'd') {
		print_hash($names->{'device'});
		my($newid)=MyUtils::get_from_user('give me the device id: ');
		$dbh->do('UPDATE TbWkWorkView SET deviceId=? WHERE id=?',undef,$newid,$f_id);
		$dbh->commit();
		$view->{'deviceId'}=$newid;
	}
	if($res eq 'l') {
		print_hash($names->{'location'});
		my($newid)=MyUtils::get_from_user('give me the location id: ');
		$dbh->do('UPDATE TbWkWorkView SET locationId=? WHERE id=?',undef,$newid,$f_id);
		$dbh->commit();
		$view->{'locationId'}=$newid;
	}
	if($res eq 'a') {
		print_hash($names->{'friend'});
		my($newid)=MyUtils::get_from_user('give me the friend id: ');
		$dbh->do('INSERT TbWkWorkViewPerson (viewerId,viewId) VALUES(?,?)',undef,$newid,$f_id);
		$dbh->commit();
	}
	if($res eq 'r') {
		$dbh->do('UPDATE TbWkWorkView SET todo=NULL WHERE id=?',undef,$f_id);
		$dbh->commit();
	}
	if($res eq 'i') {
		my($newtodo)=MyUtils::get_from_user('give me the new todo: ');
		$dbh->do('UPDATE TbWkWorkView SET todo=? WHERE id=?',undef,$newtodo,$f_id);
		$dbh->commit();
	}
	if($res eq 'u') {
		$dbh->do('UPDATE TbWkWorkView SET endViewDate=NOW() WHERE id=?',undef,$f_id);
		$dbh->commit();
	}
	if($res eq 'x') {
		MyUtils::delete_movie($dbh,$view->{'movie_id'});
		$dbh->commit();
		return 0;
	}
	return 1;
}

# let the user handle one view
sub handle_view {
	my($dbh,$rowhashref,$names)=@_;
	my($view)={
		'id' => $rowhashref->{'id'},
		'name' => $rowhashref->{'name'},
		'movie_id' => $rowhashref->{'movie_id'},
		'todo' => $rowhashref->{'todo'},
		'locationId' => $rowhashref->{'locationId'},
		'deviceId' => $rowhashref->{'deviceId'},
	};
	show_view($view,$names);
	my($res);
	$res=my_menu();
	while($res ne 'q') {
		if($debug) {
			print 'doing ['.$res.']'."\n";
		}
		if(!handle_choice($dbh,$res,$view,$names)) {
			last;
		}
		show_view($view,$names);
		$res=my_menu();
	}
	return;
}

sub main {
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
	my($sql)='SELECT TbWkWorkView.id,TbWkWork.name,TbWkWork.id as movie_id,TbWkWorkView.todo,TbWkWorkView.locationId,TbWkWorkView.deviceId FROM TbWkWork,TbWkWorkType,TbWkWorkView WHERE TbWkWorkView.todo IS NOT NULL AND TbWkWork.typeId=TbWkWorkType.id AND TbWkWorkType.name in (\'video movie\') AND TbWkWorkView.workId=TbWkWork.id';
	my($sth)=$dbh->prepare($sql);
	$sth->execute() or croak 'SQL Error: ['.$sth->errstr.']'."\n";
	my($rowhashref);
	while($rowhashref=$sth->fetchrow_hashref()) {
		handle_view($dbh,$rowhashref,$names);
	}
	$dbh->disconnect();
	return;
}

# code

main();
