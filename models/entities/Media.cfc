component displayName="Media" persistent="true" table="Media" output="no" hint="ORM logic for the new Media table, can be an image or a video." {

	property name="MediaId" fieldtype="id" generator="native" setter="false";
	// Many media can have one media type. Do not use a cascade argument here as it causes errors when a media gallery is uploaded. According to Adobe, cascade should not be used with many-to-one relationships.
	property name="MediaTypeRef" ormtype="int" fieldtype="many-to-one" cfc="MediaType" fkcolumn="MediaTypeRef" missingrowignored="true";
	// Many media can have one mime type. For the same reasons as the MediaTypeRef, don't use a cascade here.
	property name="MimeTypeRef" ormtype="int" fieldtype="many-to-one" cfc="MimeType" fkcolumn="MimeTypeRef" missingrowignored="true";
	property name="MediaFileName" ormtype="string" length="75" default="";
	property name="MediaPath" ormtype="string" length="255" default="";
	property name="MediaUrl" ormtype="string" length="255" default="";
	property name="MediaThumbnailUrl" ormtype="string" length="255" default="";
	property name="MediaTitle" ormtype="string" length="255" default="" hint="Also used for the alt tag.";
	property name="MediaCaption" ormtype="string" length="1000" default="" hint="A caption (2026-12-09, set with the API's PATCH /media/{id}).";
	property name="MediaWidth" ormtype="string" length="25" default="";
	property name="MediaHeight" ormtype="string" length="25" default="";
	property name="MediaSize" ormtype="string" length="25" default="";
	property name="FacebookOptimized" ormtype="boolean" default="0" hint="Media optimized for Facebook sharing";
	property name="TwitterOptimized" ormtype="boolean" default="0" hint="Media optimized for Twitter sharing";
	property name="GoogleOptimized" ormtype="boolean" default="0" hint="Media optimized for Google sharing";
	// Video properties (note: video data should be broken out into new Video tables in the next version)
	property name="MediaVideoDuration" ormtype="string" length="25" default="" hint="The length of the video";
	property name="MediaVideoCoverUrl" ormtype="string" length="255" default="" hint="The image URL to cover the video. Used for video types";
	property name="MediaVideoVttFileUrl" ormtype="string" length="255" default="" hint="The URL to the subtitle file. Used for video types";
	property name="ProviderVideoId" ormtype="string" length="25" default="" hint="It is difficult to extract the proper YouTube and VimeoId's from a URL on the server side as the logic is constantly changing. Instead, I am using javascript libraries that are maintained on GIT to extract the ID's and saving them to the database.";
	property name="Date" ormtype="timestamp";
}
