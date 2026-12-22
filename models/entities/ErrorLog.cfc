component displayName="ErrorLog" persistent="true" table="ErrorLog" output="no" hint="ORM logic for the new ErrorLog table. Tracks errors caught in a global onError in the Application.cfc" {

	property name="ErrorLogId" fieldtype="id" generator="native" setter="false";
	// Store the IP address and other user information
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" cascade="all";
	property name="ErrorURL" ormtype="string" default="" length="250";
	property name="ErrorEvent" ormtype="string" default="" length="125";
	property name="ErrorType" ormtype="string" default="" length="125";
	property name="ErrorMessage" ormtype="string" default="" length="500";
	property name="ErrorDetail" ormtype="string" default="" length="1500";
	property name="ErrorTemplate" ormtype="string" default="" length="500" hint="This string can get quite large";
	property name="ErrorLine" ormtype="string" default="" length="7";
	property name="Stacktrace" ormtype="string" sqltype="nvarchar(max)" default="";
	property name="DiagnosticsSent" ormtype="boolean" default="false";
	property name="NumErrors" ormtype="integer" default="1";
	property name="Resolved" ormtype="boolean" default="false";
	property name="ResolutionNotes" ormtype="string" default="" length="2500";
	property name="Date" ormtype="timestamp";
}
