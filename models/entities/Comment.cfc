component displayName="Comment" persistent="true" table="Comment" output="no" hint="ORM logic for the new Comment table" {

	property name="CommentId" fieldtype="id" generator="native" setter="false";
	// Many comments for one blog
	// There is one blog for every blog option record.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Many comments for one post
	property name="PostRef" ormtype="int" fieldtype="many-to-one" cfc="Post" fkcolumn="PostRef" cascade="all";
	// Many comments for one User
	property name="UserRef" ormtype="int" fieldtype="many-to-one" cfc="Users" fkcolumn="UserRef" cascade="all" missingrowignored="true";
	// Many comments for one commenter
	property name="CommenterRef" ormtype="int" fieldtype="many-to-one" cfc="Commenter" fkcolumn="CommenterRef" cascade="all" missingrowignored="true";
	// There is no relationship for the ParentCommentRef. We will have to use this programmatically.
	property name="ParentCommentRef" ormtype="int";
	// The CommentAssets column below is a psuedo column that is used by this object. The CommentMedia table is our link table. There are many comments with many different types of media (images and video)
	property name="CommentAssets" singularname="CommentAsset" ormtype="int" fieldtype="one-to-many" cfc="CommentMedia" fkcolumn="CommentRef" inversejoincolumn="MediaRef" cascade="all" inverse="true" missingRowIgnored="true";
	property name="CommentUuid" ormtype="string" default="";
	// Long text column. The type of this column is different for each database, so Application.cfc rewrites it to match the database that the blog was installed on (see /models/DatabaseOrmTypes.cfc). This file is shipped set up for SQL Server.
	property name="CommentString" ormtype="string" sqltype="nvarchar(max)" column="Comment" default="";
	property name="DatePosted" ormtype="timestamp";
	property name="Subscribe" ormtype="boolean" default="false";
	property name="Moderated" ormtype="boolean" default="false";
	property name="Approved" ormtype="boolean" default="false";
	property name="Promote" ormtype="boolean" default="false";
	property name="Hide" ormtype="boolean" default="false";
	property name="Spam" ormtype="boolean" default="false";
	property name="Remove" ormtype="boolean" default="false";
	property name="CommentOrder" ormtype="int";
	property name="Date" ormtype="timestamp";
}
