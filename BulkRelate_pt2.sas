%global query;
%global src_id;
%global srcentitytype;
%global query_start;
%global query_limit;
%global je_cont_location;
%put &=src_id;
%put &=je_cont_location;

%put here in pt2;
%put _ALL_;

%macro relate;
    %let base_url = %sysfunc(getoption(servicesbaseurl));
    %put &=base_url;
        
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
                write values "fromObjectTypeName" "&srcentitytype";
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
        url="&base_url./svi-datahub/links/bulk/"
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

    filename lnkresp2 temp;
    filename lrh2 temp;

    %let httpcode=;
    %let httpresp=;
    %do i=1 %to &cb_cnt;
        %let cb_var = %scan(&cb_vars, &i, ' ');
        %let cb_val = %scan(&cb_vals, &i, ' ');
        %let cb=%scan(&cb_vals,&i,' ');
        %let reltype=%scan(&cb,1,'+');
        %let relid=%scan(&cb,2,'+');
        proc http
            url="&base_url./svi-datahub/links?relationshipName=&reltype%str(&)fromEntityTypeName=&srcentitytype%str(&)fromEntityId=&src_id%str(&)toEntityTypeName=&reltype%str(&)toEntityId=&relid"
            oauth_bearer=sas_services
            method="GET"
            out=lnkresp2
            headerout=lrh2;
            headers
                "Accept"="application/json"
                "Accept"="application/vnd.sas.collection"
                "Accept-Item"="application/json"
                "Content-Type"="application/json";
        run;
        %let httpcode=&httpcode &SYS_PROCHTTP_STATUS_CODE;
        %let httpresp=&httpresp "&SYS_PROCHTTP_STATUS_PHRASE";
        
        %put &SYS_PROCHTTP_STATUS_CODE;
        %put &SYS_PROCHTTP_STATUS_PHRASE;
    %end;

    data _null_;
        file _webout;
        put '<html>';
        put '<head>';
        /*put '<link rel="stylesheet" href="/SASJobExecution/?_file=/Public/JE/QueryStyle.css">';*/
        put %unquote(%str(%'<link rel="stylesheet" href="/SASJobExecution/?_file=&je_cont_location./QueryStyle.css">%'));
        put '</head>';
        put '<body>';
        put '<h1>Link Results</h1>';
        put '<table>';
        put '<tr>';
        put '<th>Link status</th>';
        put '<th>Link type</th>';
        put '<th>Object ID</th>';
        put '<th>Status details</th>';
        put '</tr>';
        %do i=1 %to &cb_cnt;
            %let cb_var = %scan(&cb_vars, &i, ' ');
            %let cb_val = %scan(&cb_vals, &i, ' ');
            %let cb=%scan(&cb_vals,&i,' ');
            %let rcode=%scan(&httpcode,&i,' ');
            %let rphrase=%scan(&httpresp,&i,' ');
            %let reltype=%scan(&cb,1,'+');
            %let relid=%scan(&cb,2,'+');
            %let row_class="linked";
            %if "&rcode" ~= "200" %then %do;
                %let row_class="error";
            %end;
            put %unquote(%str(%'<table><tr class=&row_class>%'));
            put %unquote(%str(%'<td align="center">&rcode</td>%'));
            put %unquote(%str(%'<td align="center">&reltype</td>%'));
            put %unquote(%str(%'<td align="center">&relid</td>%'));
            put %unquote(%str(%'<td align="center">&rphrase</td>%'));
            put '</tr></table>';
        %end;
        put '</table><hr>';
        put '<form id="cbform" action="/SASJobExecution/">';
        /*put '<input	type="hidden" name="_program" value="/Public/JE/QueryTest" />';*/
        put %unquote(%str(%'<input	type="hidden" name="_program" value="&je_cont_location./QueryTest" />%'));
        put '<input	type="hidden" name="_action" value="wait" />';
        put %unquote(%str(%'<input type="hidden" name="src_id" value="&src_id" />%'));
        put %unquote(%str(%'<input type="hidden" name="query" value="&query" />%'));
        put %unquote(%str(%'<input type="hidden" name="query_start" value="&query_start" />%'));
        put %unquote(%str(%'<input type="hidden" name="query_limit" value="&query_limit" />%'));
        put '<button type="submit" id="backToQuery">Return to search results</button>';
        put '</form>';
        put '</body>';
        put '</html>';
    run;
    /*	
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
    */

%mend relate;
%relate