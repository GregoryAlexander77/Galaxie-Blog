component displayName="PostRead" persistent="true" table="PostRead" output="no" hint="ORM logic for the new PostRead table" {

	property name="PostReadId" fieldtype="id" generator="native" setter="false";
	// There can be many posts with associated media (images and video)
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" cascade="all";
	property name="UserRef" ormtype="int" fieldtype="many-to-one" cfc="Users" fkcolumn="UserRef" cascade="all";
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
