component displayName="CommentRead" persistent="true" table="CommentRead" output="no" hint="ORM logic for the new CommentRead table" {

	property name="CommentReadId" fieldtype="id" generator="native" setter="false";
	// There can be many posts with associated media (images and video)
	property name="CommentRef" ormtype="int" fieldtype="many-to-one" cfc="Comment" fkcolumn="CommentRef" cascade="all";
	property name="UserRef" ormtype="int" fieldtype="many-to-one" cfc="Users" fkcolumn="UserRef" cascade="all";
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
