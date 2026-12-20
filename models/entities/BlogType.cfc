component displayName="BlogType" persistent="true" table="BlogType" output="no" hint="ORM logic for the new BlogType table." {

	property name="BlogTypeId" fieldtype="id" generator="native" setter="false";
	property name="BlogTypeName" ormtype="string" column="BlogType" default="" length="255";
	property name="Active" ormtype="boolean" default="true";
	property name="Date" ormtype="timestamp";
}
