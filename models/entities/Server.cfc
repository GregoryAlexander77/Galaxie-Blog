component displayName="Server" persistent="true" table="Server" output="no" hint="ORM logic for the new Server table" {

	property name="ServerId" fieldtype="id" generator="native" setter="false";
	// A blog can potentially have more than one server
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	property name="ServerName" ormtype="string" default="This can be something genertic, like your hosting provider.";
	property name="ServerTimeOffset" ormtype="int" default="0" hint="If you server is not in your timezone, set the time offset using the administrative interface.";
	property name="WebpImageSupported" ormtype="boolean" default="false";
	property name="Woff2FontSupported" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
