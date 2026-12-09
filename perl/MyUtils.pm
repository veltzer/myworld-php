package MyUtils;

use strict;
use warnings;

# uses

use Carp qw(croak);
use Date::Manip;
use Config::IniFiles;
use DBI;
use File::HomeDir;

# functions

sub to_mysql {
	my($string)=@_;
	my($object)=Date::Manip::UnixDate($string,'%Y-%m-%d %T');
	if(!defined($object)) {
		croak('bad convert for ['.$string.']');
	}
	return($object);
}

sub show_menu {
	my(@entries)=@_;
	my($stop)=0;
	my($result);
	while(!$stop) {
		for(my($i)=0;$i<@entries;$i++) {
			my($entry)=$entries[$i];
			print $entry."\n";
		}
		my($response);
		$response=<>;
		# handle EOF
		if(!defined($response)) {
			croak('eof reached');
		}
		chomp($response);
		if(length($response)!=1) {
			next;
		}
		for(my($i)=0;$i<@entries;$i++) {
			my($entry)=$entries[$i];
			if($response eq substr($entry,0,1)) {
				$result=$response;
				$stop=1;
				next;
			}
		}
		if(!$stop) {
			print 'bad response'."\n";
		}
	}
	return $result;
}

sub show_yes_no_dialog {
	my($question)=@_;
	my($stop)=0;
	my($result);
	while(!$stop) {
		print STDOUT $question;
		flush STDOUT;
		my($response);
		$response=<>;
		chomp($response);
		if($response ne 'y' and $response ne 'n') {
			next;
		}
		$stop=1;
		if($response eq 'y') {
			$result=1;
		} else {
			$result=0;
		}
	}
	return $result;
}

sub get_from_user {
	my($message)=@_;
	print STDOUT $message;
	flush STDOUT;
	my($res);
	$res=<>;
	chomp($res);
	return $res;
}

sub delete_work {
	my($dbh,$f_id)=@_;
	$dbh->do('DELETE FROM TbWkWorkAuthorization WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkChapter WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkContrib WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkExternal WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkViewPerson WHERE viewId IN (SELECT id FROM TbWkWorkView WHERE workId=?)',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkView WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkReview WHERE workId=?',undef,$f_id);
	$dbh->do('DELETE FROM TbWkWorkAlias WHERE workId=?',undef,$f_id);
	return $dbh->do('DELETE FROM TbWkWork WHERE id=?',undef,$f_id);
}

# a DBI HandleError callback: DBI passes the message and the handle
sub handle_error {
	my($msg,$handle)=@_;
	croak($msg.','.$handle->err.','.$handle->state);
}

sub db_connect {
	my($rcfile)=File::HomeDir->my_home.'/.perlmyworld.ini';
	my($cfg);
	$cfg=Config::IniFiles->new( -file => $rcfile ) || croak('unable to access ini file '.$rcfile);
	my($param_user)=$cfg->val('myworld', 'username');
	my($param_pass)=$cfg->val('myworld', 'password');
	my($param_host)=$cfg->val('myworld', 'hostname');
	my($param_port)=$cfg->val('myworld', 'port');
	my($param_name)=$cfg->val('myworld', 'name');

	my($dsn)='dbi:mysql:'.$param_name;
	if(defined($param_host)) {
		$dsn.=';host='.$param_host;
	}
	if(defined($param_port)) {
		$dsn.=';port='.$param_port;
	}
	my($dbh)=DBI->connect($dsn, $param_user, $param_pass, {
		RaiseError => 1,
		AutoCommit => 0,
		PrintWarn => 1,
		PrintError => 1,
		mysql_enable_utf8 => 1,
	}) or croak 'Connection Error: '.DBI->errstr;
	#$dbh->{HandleError} =\&handle_error;
	return $dbh;
}

1;
