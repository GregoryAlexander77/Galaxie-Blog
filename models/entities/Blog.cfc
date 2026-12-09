component displayName="Blog" persistent="true" table="Blog" output="no" hint="ORM logic for the new Blog table" {

	property name="BlogId" fieldtype="id" generator="native" setter="false";
	// Many blog types to one blog
	property name="BlogTypeRef" ormtype="int" fieldtype="many-to-one" cfc="BlogType" fkcolumn="BlogTypeRef" cascade="all" missingrowignored="true" hint="Foreign Key to the BlogType.BlogTypeId";
	property name="BlogName" ormtype="string" length="50" default="";
	property name="BlogTitle" ormtype="string" length="75" default="";
	property name="BlogUrl" ormtype="string" length="255" default="";
	property name="BlogDescription" ormtype="string" length="255" default="";
	property name="BlogMetaKeywords" ormtype="string" length="255" default="";
	property name="BlogParentSiteName" ormtype="string" length="255" default="";
	property name="BlogParentSiteUrl" ormtype="string" length="255" default="";
	property name="BlogLocale" ormtype="string" length="75" default="";
	property name="BlogTimeZone" ormtype="string" length="125" default="America/Los_Angeles" hint="Use a java time zone sting that displays the proper time zone for the blog. Generally, this is where the person or business is located. This may be different than where the server resides.";
	property name="BlogServerTimeZone" ormtype="string" length="125" default="America/Los_Angeles" hint="Use a java time zone sting that displays the server's time zone. This may be different than where the server time zone.";
	property name="BlogServerTimeZoneOffset" ormtype="int" default="0";
	property name="BlogDsn" ormtype="string" length="75" default="";
	property name="BlogDatabaseType" ormtype="string" length="75" default="";
	property name="BlogDsnUserName" ormtype="string" length="75" default="";
	property name="BlogDsnPassword" ormtype="string" length="75" default="";
	property name="BlogMailServer" ormtype="string" length="125" default="";
	property name="BlogMailServerUserName" ormtype="string" length="75" default="";
	property name="BlogMailServerPassword" ormtype="string" length="75" default="";
	property name="BlogEmailFailToAddress" ormtype="string" length="75" default="";
	property name="BlogEmail" ormtype="string" length="125" default="";
	property name="CcEmailAddress" ormtype="string" length="125" default="";
	property name="SaltAlgorithm" ormtype="string" length="255" default="";
	property name="SaltAlgorithmSize" ormtype="string" length="255" default="";
	property name="HashAlgorithm" ormtype="string" length="255" default="";
	property name="ServiceKeyEncryptionPhrase" ormtype="string" length="255" default="";
	property name="BlogVersion" ormtype="string" default="3";
	property name="BlogVersionName" ormtype="string" default="Galaxie Blog 4.0" length="30";
	property name="BlogVersionDate" ormtype="timestamp";
	property name="IsProd" ormtype="boolean" default="true";
	property name="BlogInstalled" ormtype="boolean" default="false";
	property name="BlogInstallDate" ormtype="timestamp";
	property name="Date" ormtype="timestamp";

	// Foreign keys.
	// One blog to to one options (everything is stored in one row)
	// cfproperty name="BlogBlogOption" fieldtype="one-to-one" cfc="BlogOption" fkcolumn="BlogRef"
	// One Blog to to many Categories
	// cfproperty name="BlogCategory" fieldtype="one-to-many" cfc="Category" fkcolumn="CategoryRef"
	// One Blog to to many Comments
	// cfproperty name="BlogComment" fieldtype="one-to-one" cfc="Comment" fkcolumn="CommentRef"
	// One Blog to to one meta tag
	// cfproperty name="BlogComment" fieldtype="one-to-one" cfc="Comment" fkcolumn="CommentRef"

	/* 2026-12-09: Application.cfc keeps this row in memory between requests (application.BlogDbObj). Saving it, from any
	window or service, makes the next request read it again. Needs this.ormsettings.eventhandling (Application.cfc initOrm). */
	public void function postUpdate() {
		structDelete(application, "blogRowsLoaded");
	}

	public void function postInsert() {
		structDelete(application, "blogRowsLoaded");
	}

}
