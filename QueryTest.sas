%global query;
%global src_id;
%put &query;
%put &src_id;

%macro test;
	%put inside;
	%put &=query;
	filename myquery temp;
	filename lnkquery temp;
	
	
	data _null_;
		file myquery;
		/*
		put %unquote(%str(%'{"query":{"type": "text","language":"lucene","text":"&query"},"visualizations":{"1":{"type":"hits"},"2":{"type":"summary","start":1,"limit":5}}}%'));
		*/
		put %unquote(%str(%'{"query":{"type": "text","language":"lucene","text":"&query"},"visualizations":{"1":{"type":"hits"},"2":{"type":"summary","start":1}}}%'));
	run;
	data _null_;
		infile myquery _infile_=line;
		input;
		list;
	run;
	
	data _null_;
		file lnkquery;
		put %unquote(%str(%'{"_entityId":"&src_id","_entityTypeName":"crime_report","_fromEntityTypeName":"crime_report","_relationshipName":"location"}%'));
	run;
	data _null_;
		infile lnkquery _infile_=line;
		input;
		list;
	run;
	
	libname _ALL_ clear;
	
	libname jtmp JSON fileref=myquery;
	/*
	proc datasets lib=jtmp; run;
	proc print data=jtmp.alldata; run;
	*/
	filename qresp temp;
	filename lnkresp temp;
	
	proc http
		url="http://sasserver.demo.sas.com/svi-sand/searches/"
		oauth_bearer=sas_services
		in=myquery
		method="POST"
		out=qresp;
		headers
			"Accept"="application/json"
			"Accept"="application/vnd.sas.sand.search.response+json"
			"Accept"="application/vnd.sas.error+json"
			"Content-Type"="application/json";
	run;	
	
	filename lrh temp;
	proc http
		url="http://sasserver.demo.sas.com/svi-datahub/links?_fromEntityTypeName=crime_report%str(&)_entityTypeName=crime_report%str(&)_entityId=&src_id%str(&)_relationshipName=location"
		oauth_bearer=sas_services
		method="GET"
		out=lnkresp
		headerout=lrh;
		headers
			"Accept"="application/json"
			"Accept"="application/vnd.sas.collection"
			"Accept-Item"="application/json"
			"Content-Type"="application/json";
	run;

	%put here;

	
	libname rtmp JSON fileref=qresp;
	proc print data=rtmp.__results; run;
	proc print data=rtmp.results_fields; run;
	
	proc contents data=rtmp._all_; run;
	
	libname ltmp JSON fileref=lnkresp;
	proc print data=ltmp.items; run;
	
	proc contents data=rtmp._all_; run;
	
	data all_results;
		merge rtmp.__results(in=a) rtmp.results_fields(in=b rename=(type=fieldType));
		by ordinal_results;
		if a and b;
	run;
	proc print data=all_results; run;
	
	data _null_;
		file _webout;
		put '<html>';
		put '<body>';
		put '<h1>Search Results</h1>';
		*put '<form id="cbform" action="/SASJobExecution/" method="post">';
		put '<form id="cbform" action="/SASJobExecution/">';
		put '<input	type="hidden" name="_program" value="/Public/QueryTest_pt2" />';
		put '<input	type="hidden" name="_action" value="execute" />';
		put %unquote(%str(%'<input type="hidden" name="src_id" value="&src_id" />%'));
		put '<table><tr><td><table>';
	run;
	
	data _null_;
		file _webout;
		set all_results;
		by ordinal_results;
		last_ord=lag(ordinal_results);
		if first.ordinal_results then do;
			put '</table></td></tr></table><hr><table>';
			put '<tr>';
			put '<td width="100px" align="center"><input type="checkbox" id="cb_' ordinal_results+(-1) '" name="cb_' ordinal_results+(-1) '" value="' type +(-1) '+' id+(-1) '"></td>';
			put '<td><table>';
			put '<tr><th>' typeLabel+(-1) '</th><td>' Label+(-1) '</td></tr>';
			put '<tr><th></th><td></td></tr>';
		end;
		put '<tr><td align="left" valign="top">' name+(-1) ':</td><td>' value+(-1) '</td></tr>';
	run;
	data _null_;
		file _webout;
		put '</table></td></tr></table><hr>';
		put '<button type="submit">Submit</button>';
		put '</form>';
		/*
		put '<script>';
		put '  const form = document.getElementById("cbform");';
		put '  form.addEventListener("submit", function(event) {';
  		put '    event.preventDefault();';
		put '    console.log("Form submission intercepted!");';
		put '  });';
		put '</script>';
		*/
		put '</body>';
		put '</html>';
	run;
	
	
	data _null_;
		infile qresp _infile_=line;
		input;
		list;
	run;
	
	data _null_;
		infile lnkresp _infile_=line;
		input;
		list;
	run;	
	data _null_;
		infile lrh _infile_=line;
		input;
		list;
	run;
	
	/*ods html close;*/
%mend test;



%test;
