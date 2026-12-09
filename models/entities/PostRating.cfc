component displayName="PostRating" persistent="true" table="PostRating" output="no" hint="ORM logic for the new PostRating table. This can handle boolean like/dislikes, or a rating system" {

	property name="PostRatingId" fieldtype="id" generator="native" setter="false";
	// There can be many posts with a reaction
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" cascade="all";
	property name="UserRef" ormtype="int" fieldtype="many-to-one" cfc="Users" fkcolumn="UserRef" cascade="all";
	property name="AnonymousUserRef" ormtype="int" fieldtype="many-to-one" cfc="AnonymousUser" fkcolumn="AnonymousUserRef" cascade="all";
	property name="Helpful" ormtype="boolean";
	property name="Unhelpful" ormtype="boolean";
	property name="Rating" ormtype="integer";
	property name="Date" ormtype="timestamp";
}
