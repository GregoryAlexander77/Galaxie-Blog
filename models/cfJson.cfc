component displayname="CfJson" hint="Cfc to convert a cf query into a JSON object." name="CfJson" {

	// //***********************************************************************************************
	// 					Notes
	// //************************************************************************************************

	// convertCfQuery2JsonStruct is used for telerik and other jQuery grids. The output is like so:
	//    {"data":[{"email":"pat@example.com","city":"Springfield","id":42,"typeref":1,"phone":"(555) 010-0000","address":"100 Main Street","name":"Pat Example","date":"2014-11-20 13:33:35.947","company":"Example Company","isactive":1}]}
	//
	// And toJson returns data like so:
	// [{"email":"pat@example.com","city":"Springfield","id":42,"typeref":1,"phone":"(555) 010-0000","address":"100 Main Street","name":"Pat Example","date":"2014-11-20 13:33:35.947","company":"Example Company","isactive":1}]
	//
	// When using the convertCfQuery2JsonStruct method on the search.cfm page:
	// {"data":[{"email":"pat@example.com","city":"Springfield","id":42,"typeref":1,"phone":"(555) 010-0000","address":"100 Main Street","name":"Pat Example","date":"November, 20 2014 13:33:35","company":"Example Company","isactive":1}]}
	//
	// Here is an example of how to get the data from the server:
	// // Get the notifications from the server
	// jQuery.ajax({
	// 	type: 'post',
	// 	url: '/example/ajaxCalls.cfc?method=getNotification',
	// 	data: { // method and the arguments
	// 		method: "getNotification",
	// 		dateTime: "hello"
	// 	},
	// 	dataType: "json",
	// 	success: result, // calls the result function.
	//
	// 	error: function(ErrorMsg) {
	// 	   console.log('Error' + ErrorMsg);
	// 	}
	// });
	//
	// An individual item can be found like so: alert(result.data[0]['name']);
	//
	// Or using a simple loop with the column name of the feild like so:
	// for(var i=0; i < result.data.length; i++){
	// 	// Get the data held in the row in the array.
	// 	alert(result.data[i]['notification'])
	// }
	//
	// A bit more complex is something like this, but you will probably never need it:
	// Using a for item key loop:
	// function result(result) {
	// 	var item, key;
	// 	for (item in result.data) {
	// 		for (key in result.data[item]) {
	// 			alert(result.data[item][key]);
	// 		}
	// 	}
	// }
	//
	// Using a typical for loop with an index:
	// function result(result){
	// 	// Loop thru the outer object (data)
	// 	for(var i=0; i < result.data.length; i++){
	// 		// Get the data held in the row in the array.
	// 		var obj = result.data[i];
	// 		// Create an inner for loop
	// 		for(var key in obj){
	// 			// Set the values.
	// 			var attrName = key;
	// 			var attrValue = obj[key];
	// 			//your condition goes here then append it if satisfied
	// 			//alert(attrName);
	// 		}
	// 	}
	// }
	//
	// Using a jQuery each function on the inner object:
	// function result(result){
	// 	// Loop thru the outer object (data)
	// 	for(var i=0; i < result.data.length; i++){
	// 		var obj = result.data[i];
	// 		// For the inner object, we will use the jQuery each function
	// 		$.each(obj, function( key, value ) {
	// 			alert(value);
	// 		});
	// 	}
	// }
	//
	// If you are using Ben Nadels toJson function use:
	// function result(result){
	// 	// Loop thru the outer object (rows)
	// 	for(var i=0; i < result.length; i++){
	// 		var obj = result[i];
	// 		// For the inner object, we will use the jQuery each function
	// 		$.each(obj, function( key, value ) {
	// 			alert(value);
	// 		});
	// 	}
	// }

	public function convertCfQuery2JsonStruct(required query queryObj, string contentType="json", boolean includeDataHandle="false", string dataHandleName="data", boolean includeTotal="false", boolean overRideTotal="false", any newTotal="false" hint="On grids that use serverside paging on kendo grids, we need to override the total.", boolean removeStringHtmlFormatting="true", string columnThatContainsHtmlStrings="", boolean convertColumnNamesToLowerCase="false" hint="Because Javascript is case sensitive, you may just want to convert everything to lower case.") output="false" hint="convert a ColdFusion query object into to array of structures returned as a json array." {
		// Totals for Kendo Grid pagination
		// Optional arguments to over ride the total which is used when the grids use serverside paging.
		// Optional arguments to enable the function to clean up the HTML in the notes column for the grid. Without these arguments, the html which formats the data will also be displayed in the grid.
		// Note: if you are trying to clean strings, it will fail if the datatype is anything other than a string. You must also provide the column name that you want to clean.
		var rs = {};
		// implicit structure
		rs.results = [];
		// implicit array
		// Set the convertColumnNamesToLowerCase var. I don't want to write arguments.convertColumnNamesToLowerCase everytime I reference this
		convertColumnNamesToLowerCase = arguments.convertColumnNamesToLowerCase;
		// Get the columns.
		if (application.serverProduct eq 'Lucee' and !convertColumnNamesToLowerCase) {
			// Get a list of columns for Lucee if we are not converting to lcase. The getColumnList method in Lucee preserves the column case
			rs.columnList = listSort(queryObj.getColumnlist(false), "text" );
		} else {
			// Force the columns into lower case
			rs.columnList = lCase(listSort(queryObj.columnlist, "text" ));
		}
		// We need to use special logic to preserve the case when using ColdFusion. Revisit this as it may no longer be needed after CF11
		if (!application.serverProduct eq 'Lucee' and !convertColumnNamesToLowerCase) {
			// Get the column label, which is the actual name of the column that is not forced into uppercase as the columnList is. Note: the getMeta() function will return a two column array object with the numeric index along with the value. We need to convert this into a list.
			realColumnList = arrayToList(queryObj.getMeta().getcolumnlabels());
		}
		// Loop over the query object and build a structure of arrays
		cfloop(query="queryObj") {
			// Create a temporary structure to hold the data.
			rs.temp = {};
			// Loop thru the columns.
			cfloop(list=rs.columnList, index="rs.col") {
				// To remove any formatting and get the string, we will use a Java object to turn an html object into a valid xml doc, and then use xml processing to get to the underlying string.
				if (convertColumnNamesToLowerCase or application.serverProduct eq 'Lucee') {
					// Get the column name. When using ACF we have already lower cased the column names above. With Lucee, the column names should already be in the proper case
					columnName = rs.col;
				} else {
					// cfif convertColumnNamesToLowerCase
					// Find the index in our realColumnList
					realColumnNameIndex = listFindNoCase(realColumnList, rs.col);
					// Get at the value.
					columnName = listGetAt(realColumnList, realColumnNameIndex);
				}
				// cfif convertColumnNamesToLowerCase
				// Set the value of the column
				columnValue = queryObj[rs.col][queryObj.currentrow];
				// Remove HTML formatting if applicable
				if (removeStringHtmlFormatting) {
					if (columnName eq columnThatContainsHtmlStrings) {
						firstPass = getStringFromHtml(columnValue);
						// We have to do two passes here unfortunately. The first pass returns a string with the em tags, the 2nd pass should clear all formatting. Will revisit this when I have more time.
						columnValue = getStringFromHtml(firstPass);
					}
				}
				// cfif removeStringHtmlFormatting
				// Insert both the structure key and value.
				rs.temp[columnName] = columnValue;
			}
			// cfloop list="#rs.columnList#" index="rs.col"
			// Return the recordcount. This is needed on certain grids to display the total number of records.
			// Note: With CF2021, I can't figure out how to properly put this at the end of the array. My temporary workaround is to put the total for every record in the query object.
			if (arguments.includeTotal) {
				if (arguments.overRideTotal) {
					rs.temp["total"] = arguments.newTotal;
				} else {
					rs.temp["total"] = queryObj.recordcount;
				}
			}
			// cfif arguments.includeTotal
			// Append the results array with the temporary structure
			arrayAppend( rs.results, rs.temp );
		}
		// Build the final structure.
		json.data = {};
		// Include the data handle if needed
		if (includeDataHandle) {
			json.data[dataHandleName] = rs.results;
		} else {
			json.data = rs.results;
		}
		if (application.serverProduct eq 'Lucee') {
			jsonString = json.data;
		} else {
			jsonString = serializeJson(json.data,"struct");
		}
		// Return it
		return jsonString;
	}

	public function convertHqlQuery2JsonStruct(required array hqlQueryObj hint="Include a variable that contains the HQL data. This should be a HQL query with the mapped column names (ie SELECT new Map (UserId, ...)", boolean includeDataHandle="true" hint="Some libraries and widgets need a data handle in front of the data.", string dataHandleName="data", boolean includeTotal="false", boolean overRideTotal="false", any newTotal="false" hint="On grids that use serverside paging on kendo grids, we need to override the total.", any serializeData="true" hint="When using Lucee, the data is serialized twice when using a json return format with AJAX. Set this to false when using Lucee with AJAX. Only use this with Lucee and AJAX.") {
		// Optional arguments to over ride the total which is used when the grids use serverside paging.
		// I revised this function that was orginally found at
		// https://adrianmoreno.com/2012/05/11/arraycollectioncfc-a-custom-json-renderer-for-coldfusion-queries.html
		// Create the outer structure
		json.data = {};
		// Include the data handle if needed
		if (includeDataHandle) {
			json.data[dataHandleName] = hqlQueryObj;
		} else {
			json.data = hqlQueryObj;
		}
		// Return the recordcount. This is needed on certain grids to display the total number of records.
		if (includeTotal) {
			if (overRideTotal) {
				// Note: on virtual grids, when you don't include the total (which other than debugging, is never the case, there will be an error here (can't convert 'total' to a number). If debugging, put some random numeric value here.
				json.data["total"] = newTotal;
			} else {
				json.data["total"] = arrayLen(hqlQueryObj);
			}
		}
		// Note: Lucee's JSON response will have backslashes as it is serializing the data twice when using AJAX. To prevent this, we will test if the data is already in JSON format before serializing it.
		if (serializeData) {
			return serializeJson(json.data);
		} else {
			return json.data;
		}
	}

	public function convertCfQuery2JsonStructForVirtualGrid(required query queryObj, string contentType="json", boolean includeDataHandle="true", string dataHandleName="data", boolean includeTotal="true", boolean overRideTotal="false", any newTotal="false" hint="On grids that use serverside paging on kendo grids, we need to override the total.", boolean removeStringHtmlFormatting="true", string columnThatContainsHtmlStrings="", boolean convertColumnNamesToLowerCase="false" hint="Because Javascript is case sensitive, you may just want to convert everything to lower case.") output="false" hint="convert a ColdFusion query object into to array of structures returned as a json array. This has been specially designed for for Kendo virtual Grids" {
		// Optional arguments to over ride the total which is used when the grids use serverside paging.
		// Optional arguments to enable the function to clean up the HTML in the notes column for the grid. Without these arguments, the html which formats the data will also be displayed in the grid.
		// Note: if you are trying to clean strings, it will fail if the datatype is anything other than a string. You must also provide the column name that you want to clean.
		var rs = {};
		// implicit structure creation
		rs.results = [];
		// implicit array creation
		// Get the columns.
		rs.columnList = lCase(listSort(queryObj.columnlist, "text" ));
		if (not convertColumnNamesToLowerCase) {
			// Get the column label, which is the actual name of the column that is not forced into uppercase as the columnList is. Note: the getMeta() function will return a two column array object with the numeric index along with the value. We need to convert this into a list.
			realColumnList = arrayToList(queryObj.getMeta().getcolumnlabels());
		}
		// Loop over the query object and build a structure of arrays
		cfloop(query="queryObj") {
			rs.temp = {};
			// temporary structure
			cfloop(list=rs.columnList, index="rs.col") {
				// To remove any formatting and get the string, we will use a Java object to turn an html object into a valid xml doc, and then use xml processing to get to the underlying string.
				if (convertColumnNamesToLowerCase) {
					// Get the lower cased column name (it was forced into a lower case up above).
					columnName = rs.col;
				} else {
					// Find the index in our realColumnList
					realColumnNameIndex = listFindNoCase(realColumnList, rs.col);
					// Get at the value.
					columnName = listGetAt(realColumnList, realColumnNameIndex);
				}
				columnValue = queryObj[rs.col][queryObj.currentrow];
				if (removeStringHtmlFormatting) {
					if (columnName eq columnThatContainsHtmlStrings) {
						firstPass = getStringFromHtml(columnValue);
						// We have to do two passes here unfortunately. The first pass returns a string with the em tags, the 2nd pass should clear all formatting. Will revisit this when I have more time.
						columnValue = getStringFromHtml(firstPass);
					}
				}
				rs.temp[columnName] = columnValue;
			}
			arrayAppend( rs.results, rs.temp );
		}
		// Build the final structure.
		rs.data = {};
		// final structure
		// Include the data handle if needed
		if (includeDataHandle) {
			rs.data[dataHandleName] = rs.results;
		} else {
			rs.data = rs.results;
		}
		// Return the recordcount. This is needed on certain grids to display the total number of records.
		if (includeTotal) {
			if (overRideTotal) {
				// Note: on virtual grids, when you don't include the total (which other than debugging, is never the case, there will be an error here (can't convert 'total' to a number). If debugging, put some random numeric value here.
				rs.data["total"] = newTotal;
			} else {
				rs.data["total"] = queryObj.recordcount;
			}
		}
		return serializeJSON(rs.data);
	}

	public function convertQueryRow2JavascriptObj(required query queryObj, required numeric rowNumber hint="Pass in the row number of the query object in order to create a separate javascript object for the given row") output="false" hint="Very similiar to convertCfQuery2JsonStruct, but this function convert a row within a query into a simple javascript object without the square brackets. This is used on the client side when populating the query results into an array that can be manipulated using javascript in order to stuff the array object into forms." {
		// Create the implicit structure to hold the results.
		var rs.results = {};
		// Get the column list in the proper case. Note: I am stuffing the column name into Java dot notation in order to keep the proper casing.
		rs.columnList = arrayToList(queryObj.getMeta().getcolumnlabels());
		// Loop over the columns.
		cfloop(list=rs.columnList, index="columnName") {
			// Get the value of the selected row.
			columnValue = queryObj[columnName][arguments.rowNumber];
			// Insert the name value pair into the structure.
			structInsert(rs.results, columnName, columnValue, true);
		}
		// Return it.
		return serializeJSON(rs.results);
	}

	// Based on Ben Nadels function. I changed it a bit, this only returns structure of strings. See ToJavascript on google for the original notes.
	public string function toJson(required any Data) output="false" hint="Based on CFJASON {http://jehiah.com/projects/cfjson/}, this converts ColdFusion structures to Javascript Object Notation. Returns a structure of strings. Depracated by my new convertCfQuery2JsonStruct functions. " {
		// Define the local scope.
		var LOCAL = StructNew();

		// Create an object to store the output. We are going to use
		// a java string buffer as there may be a large amount of
		// concatination.
		LOCAL.Output = CreateObject( "java", "java.lang.StringBuffer" ).Init();

		// Check to see if the data is an array.
		if (IsArray( ARGUMENTS.Data )){

		    // Loop over the array to encode the items.
		    for (LOCAL.Index = 1 ; LOCAL.Index LTE ArrayLen( ARGUMENTS.Data ) ; LOCAL.Index = (LOCAL.Index + 1)){

		        // Encode the value at this index. Call the function
		        // recursively as this could be any kind of data.
		        LOCAL.Value = toJson( ARGUMENTS.Data[ LOCAL.Index ] );

		        // Check to see if we are appending to a current value.
		        if (LOCAL.Output.Length()){
		            LOCAL.Output.Append( "," );
		        }

		        // Append the encoded value.
		        LOCAL.Output.Append( LOCAL.Value );

		    }

		    // Return the encoded values in an array notation.
		    return( "[" & LOCAL.Output.ToString() & "]" );

		// Check to see if we have a structure.
		} else if (IsStruct( ARGUMENTS.Data )){

		    // Check to see if the structure is empty. If it is, then
		    // we don't have to do any more work, just return the
		    // empty object notation.
		    if (StructIsEmpty( ARGUMENTS.Data )){
		        return( "{}" );
		    }

		    // Get the array of keys in the structure.
		    LOCAL.Keys = StructKeyArray( ARGUMENTS.Data );

		    // Loop over the keys in the structure.
		    for (LOCAL.Index = 1 ; LOCAL.Index LTE ArrayLen( LOCAL.Keys ) ; LOCAL.Index = (LOCAL.Index + 1)){

		        // Encode the value at this index. Call the function
		        // recursively as this could be any kind of data.
		        LOCAL.Value = toJson( ARGUMENTS.Data[ LOCAL.Keys[LOCAL.Index] ] );

		        // Check to see if we are appending to a current value.
		        if (LOCAL.Output.Length()){
		            LOCAL.Output.Append( "," );
		        }

		        // Append the encoded value.
		        LOCAL.Output.Append( """" & LCase( LOCAL.Keys[LOCAL.Index] ) & """:" & LOCAL.Value );

		    }

		    // Return the encoded values in an object notation.
		    return( "{" & LOCAL.Output.ToString() & "}" );

		// Check to see if this is some sort of other object.
		} else if (IsObject( ARGUMENTS.Data )){

		    // We found an object that is not a built in type...
		    // return an unknown type.
		    return( "unknown-obj" );

		// Check to see if we have a simple, numeric value.
		} else if (IsSimpleValue( ARGUMENTS.Data ) AND IsNumeric( ARGUMENTS.Data )){

		    // Return the number as a string.
		    return( ToString( ARGUMENTS.Data ) );

		// Check to see if we have a simple value.
		} else if (IsSimpleValue( ARGUMENTS.Data )){

		    // Return the value encoded for Javascript.
		    return( """" & JSStringFormat( ToString( ARGUMENTS.Data ) ) & """" );

		// Check to see if we have a query.
		} else if (IsQuery( ARGUMENTS.Data )){

		    // We are going to convert the query into an array or
		    // structures. This is going to be somewhat slower than
		    // going straight from the query to javascript, but I
		    // think it will make the query more usable.

		    // Start by getting an array of the columns.
		    LOCAL.Columns = ListToArray( ARGUMENTS.Data.ColumnList );

		    // Create an array for the value.
		    LOCAL.TempData = ArrayNew( 1 );

		    // Loop over the rows in the query to create structures.
		    for (LOCAL.RowIndex = 1 ; LOCAL.RowIndex LTE ARGUMENTS.Data.RecordCount ; LOCAL.RowIndex = (LOCAL.RowIndex + 1)){

		        // Create a structure for the current row.
		        LOCAL.TempRow = StructNew();

		        // Loop over the columns to add values to the strucutre.
		        for (LOCAL.Column = 1 ; LOCAL.Column LTE ArrayLen( LOCAL.Columns ) ; LOCAL.Column = (LOCAL.Column + 1)){

		            // Add the column value to the structure.
		            LOCAL.TempRow[ LOCAL.Columns[ LOCAL.Column ] ] = ARGUMENTS.Data[ LOCAL.Columns[ LOCAL.Column ] ][ LOCAL.RowIndex ];

		        }

		        // Append the structure to the data array.
		        ArrayAppend( LOCAL.TempData, LOCAL.TempRow );

		    }

		    // ASSERT: At this point, we have converted the query
		    // into array of structs. Now encode it.

		    // No need to return with object notation since the JS
		    // encoding of the array will take care of that for us.
		    return( toJson( LOCAL.TempData ) );

		// Check for default case.
		} else {

		    // If we got this far, then we found a type that we
		    // are not able to serialize.
		    return( "unknown" );

		}
	}

	// *********************************************************************** Helper functions ***********************************************************************
	   /**
		* @hint Parses HTML for strings, and returns the string into a 'clean' xml string. In order to accomplish this, we are going to use a Java object, tagSoup, to take a string and to format it into proper xml. Once the string is converted, we will use a native coldfusion xml search function to eliminate formatting on the string. This is done in c style syntax to make it easier to work with Java (Java does not use tag based arguments).It returns a simple string.
		* @arg1 htmlContent 
	*/
	// I take an HTML string and parse it into an XML(XHTML)
	// document. This is returned as a standard ColdFusion XML
	// document.
	function customHtmlParse( htmlContent, disableNamespaces = true ){
		if ( len(htmlContent) gt 0 ){

			// Create an instance of the Xalan SAX2DOM Java class as the
			// recipient of the TagSoup SAX (Simple API for XML) compliant
			// events. TagSoup will parse the HTML and announce events as
			// it encounters various HTML nodes. The SAX2DOM instance will
			// listen for such events and construct a DOM tree in response.
			var saxDomBuilder = createObject( "java", "com.sun.org.apache.xalan.internal.xsltc.trax.SAX2DOM" ).init(javacast("boolean", true));

			// Create our TagSoup parser.
			var tagSoupParser = createObject( "java", "org.ccil.cowan.tagsoup.Parser" ).init(javacast("boolean", true));

			// Check to see if namespaces are going to be disabled in the
			// parser. If so, then they will not be added to elements.
			if (disableNamespaces){

				// Turn off namespaces - they are lame an nobody likes
				// to perform xmlSearch() methods with them in place.
				tagSoupParser.setFeature(
					tagSoupParser.namespacesFeature,
					javaCast( "boolean", false )
				);
			}

			// Set our DOM builder to be the listener for SAX-based
			// parsing events on our HTML.
			tagSoupParser.setContentHandler( saxDomBuilder );

			// Create our content input. The InputSource encapsulates the
			// means by which the content is read.
			var inputSource = createObject( "java", "org.xml.sax.InputSource" ).init(
				createObject( "java", "java.io.StringReader" ).init( htmlContent )
			);

			// Parse the HTML. This will trigger events which the SAX2DOM
			// builder will translate into a DOM tree.
			tagSoupParser.parse( inputSource );

			// Now that the HTML has been parsed, we have to get a
			// representation that is similar to the XML document that
			// ColdFusion users are used to having. Let's search for the
			// ROOT document and return is.

			value = xmlSearch( saxDomBuilder.getDom(), "/node()" )[ 1 ];
		} else {
			value = '';
		}
		return(value);

	}

	function getStringFromHtml(htmlContent){
		/**
		* @hint Parses HTML for strings, and returns the string into a 'clean' xml string.
		* @arg1 htmlConent 
		*/

		if ( len(htmlContent) gt 0 ){
			// Parse the HTML into a valid XML document.
			xhtml = customHtmlParse( htmlContent );
			// Now that we have a proper xhtml document, we will use ColdFusions native xml search method to extract the innner text.

			// Extract the entire string from the notes section and get rid of all other formatting tags.
			cleanedString = xmlSearch( xhtml, "/html/string()" );
		} else {
			cleanedString = '';
		}
		return(cleanedString);
	}

	// This makes a json string more readable. It is used to display the JSON-LD. This was found at http://chads-tech-blog.blogspot.com/2016/10/format-json-string-in-coldfusion.html
	function formatJson(any JSONString="" hint="JSON string to be formatted", any indentCharacters=Chr(9) hint="Character(s) to use for indention") hint="Indents JSON to make it more readable" {
		local.inQuotes = false;
		local.indent = 0;
		local.returnString = "";
		local.stringLength = Len(arguments.JSONString);
		for (i = "1"; i <= local.stringLength; i++) {
			local.currChar = Mid(arguments.JSONString, i, 1);
			if (i lt local.stringLength - 1) {
				local.nextChar = Mid(arguments.JSONString, i + 1, 1);
			} else {
				local.nextChar = "";
			}
			if (local.currChar eq '"') {
				local.inQuotes = !local.inQuotes;
			}
			if (local.inQuotes) {
				local.returnString = local.returnString & local.currChar;
			} else {
				switch (local.currChar) {
					case "{":
						local.indent = local.indent + 1;
						local.returnString = local.returnString & "{" & chr(10) & chr(13) & RepeatString(arguments.indentCharacters, local.indent);
						break;
					case "}":
						local.indent = local.indent - 1;
						local.returnString = local.returnString & chr(10) & chr(13) & RepeatString(arguments.indentCharacters, local.indent) & "}";
						if (local.nextChar neq ",") {
							local.returnString = local.returnString & chr(10) & chr(13);
						}
						break;
					case ",":
						local.returnString = local.returnString & "," & chr(10) & chr(13) & RepeatString(arguments.indentCharacters, local.indent);
						break;
					case ":":
						if (local.nextChar neq " ") {
							local.returnString = local.returnString & ": ";
						}
						break;
					default:
						local.returnString = local.returnString & local.currChar;
						break;
				}
			}
		}
		return trim(local.returnString);
	}
}
