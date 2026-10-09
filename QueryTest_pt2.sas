%global src_id;
%put &=src_id;

%put here in pt2;
%put _ALL_;

%macro relate;
	
proc sql noprint;
    select name, value into :cb_vars separated by ' ', :cb_vals separated by ' ' from sashelp.vmacro where upper(name) like 'CB%';
quit;

%put &=cb_vars;
%put &=cb_vals;

%let cb_cnt = %sysfunc(countw(&cb_vars, %str( )));

filename bulkrel temp;

%local i;
%let nl = %str(resetd newline;);

proc json out=bulkrel pretty;
    write open object;
    	write values "items";
        write open array;
	      %do i=1 %to &cb_cnt;
	      %let cb=%scan(&cb_vals,&i,' ');
	      %let reltype=%scan(&cb,1,'+');
	      %let relid=%scan(&cb,2,'+');
	      	write open object;
        	write values "@type" "DocumentLink";
        	write values "relationshipTypeName" "&relType";
        	/*
        	write values "fieldValues";
        	write open object;
        		write values "LinkField1" "Test Value 1";
        		write values "LinkField2" "Test Value 2";
        	write close;
        	*/
        	write values "fromObjectTypeName" "crime_report";
        	write values "fromObjectId" "&src_id";
	        write values "toObjectTypeName" "&reltype";
        	write values "toObjectId" "&relid";
        	write close;
        	%end;
        write close;
    write close;
quit;

data _null_;
	infile bulkrel _infile_=line;
	input;
	list;
run;

	filename relresp temp;
	filename relhdr temp;
	
	proc http
		url="http://sasserver.demo.sas.com/svi-datahub/links/bulk/"
		oauth_bearer=sas_services
		in=bulkrel
		method="POST"
		out=relresp
		headerout=relhdr;
		headers
			"Accept"="application/json"
			"Accept"="application/vnd.sas.collection+json"
			"Accept"="application/vnd.sas.error+json"
			"Content-Type"="application/vnd.sas.collection+json";
	run;
	
	data _null_;
		infile relresp _infile_=line;
		input;
		list;
	run;	
	data _null_;
		infile relhdr _infile_=line;
		input;
		list;
	run;

	
%let nl = %str(resetd newline;);

proc stream outfile=_webout resetdelim='resetd';
BEGIN
<html>&nl
<head>&nl
<title>Selected Results</title>&nl
</head>&nl
<body>&nl
    <h1>Results</h1>&nl
    <p>&src_id</p>&nl
    %do i=1 %to &cb_cnt;
    <p>%scan(&cb_vars, &i, ' ')</p>&nl
    <p>%scan(&cb_vals, &i, ' ')</p>&nl
    %end;
</body>&nl
</html>
;;;;

%mend relate;
%relate