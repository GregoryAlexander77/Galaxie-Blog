component displayName="Container" persistent="true" table="Container" output="no" hint="ORM logic for the new Container table" {

	property name="ContentContainerId" fieldtype="id" generator="native" setter="false";
	// Many Pages for one blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// A psuedo column to determine the templates for each page.
	property name="ContainerName" ormtype="string" missingRowIgnored="true";
	// Long text column. The type of this column is different for each database, so Application.cfc rewrites it to match the database that the blog was installed on (see /models/DatabaseOrmTypes.cfc). This file is shipped set up for SQL Server.
	property name="ContainerContent" ormtype="string" sqltype="nvarchar(max)" default="";
	property name="ContainerPath" ormtype="string" length="250" default="";
	property name="ContainerUrl" ormtype="string" length="250" default="";
	property name="LastCached" ormtype="date";
	// We need an actual date property without the timestamp for the date search.
	property name="Date" ormtype="date";
}
