component displayName="PostMedia" persistent="true" table="PostMedia" output="no" hint="ORM logic for the new PostMedia table" {

	property name="PostMediaId" fieldtype="id" generator="native" setter="false";
	// There can be many posts with associated media (images and video)
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" cascade="all";
	property name="MediaRef" ormtype="int" fieldtype="many-to-one" cfc="Media" fkcolumn="MediaRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
