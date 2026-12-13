@IsTest
private class McpToolsTests {
    @TestSetup
    static void seed() {
        Account a = new Account(Name = 'Acme Robotics', Industry = 'Manufacturing', BillingCity = 'Pune', BillingCountry = 'India');
        insert a;
        insert new Contact(AccountId = a.Id, FirstName = 'Asha', LastName = 'Rao', Title = 'CTO', Email = 'asha@acme.test');
        insert new List<Opportunity>{
            new Opportunity(AccountId = a.Id, Name = 'Acme expansion', StageName = 'Prospecting', Amount = 50000, CloseDate = Date.today().addDays(10)),
            new Opportunity(AccountId = a.Id, Name = 'Acme renewal', StageName = 'Negotiation/Review', Amount = 20000, CloseDate = Date.today().addDays(-2))
        };
    }

    static Id accountId() {
        return [SELECT Id FROM Account WHERE Name = 'Acme Robotics' LIMIT 1].Id;
    }

    @IsTest
    static void searchFindsAccountAndReturnsId() {
        McpSearchAccounts.Request req = new McpSearchAccounts.Request();
        req.query = 'acme';
        McpSearchAccounts.Result r = McpSearchAccounts.search(new List<McpSearchAccounts.Request>{ req })[0];
        Assert.isTrue(r.ok, r.message);
        Assert.areEqual(1, r.count);
        Assert.isTrue(r.accounts.contains(accountId()), r.accounts);
        Assert.isTrue(r.accounts.contains('Pune, India'), r.accounts);
    }

    @IsTest
    static void searchRejectsShortQueryAndEscapesWildcards() {
        McpSearchAccounts.Request shortReq = new McpSearchAccounts.Request();
        shortReq.query = ' a ';
        McpSearchAccounts.Request wild = new McpSearchAccounts.Request();
        wild.query = '%%';
        List<McpSearchAccounts.Result> rs = McpSearchAccounts.search(new List<McpSearchAccounts.Request>{ shortReq, wild });
        Assert.isFalse(rs[0].ok);
        Assert.isTrue(rs[1].ok);
        Assert.areEqual(0, rs[1].count, 'a literal %% must not match every account');
    }

    @IsTest
    static void briefCoversContactsAndOpportunities() {
        McpAccountBrief.Request req = new McpAccountBrief.Request();
        req.accountId = accountId();
        McpAccountBrief.Result r = McpAccountBrief.brief(new List<McpAccountBrief.Request>{ req })[0];
        Assert.isTrue(r.ok, r.message);
        Assert.isTrue(r.brief.contains('Asha Rao'), r.brief);
        Assert.isTrue(r.brief.contains('Acme expansion'), r.brief);
        Assert.isTrue(r.brief.contains('$50,000'), r.brief);
    }

    @IsTest
    static void briefGuidesTheAiOnBadIds() {
        McpAccountBrief.Request junk = new McpAccountBrief.Request();
        junk.accountId = 'not-an-id';
        McpAccountBrief.Request contactId = new McpAccountBrief.Request();
        contactId.accountId = [SELECT Id FROM Contact LIMIT 1].Id;
        List<McpAccountBrief.Result> rs = McpAccountBrief.brief(new List<McpAccountBrief.Request>{ junk, contactId });
        Assert.isFalse(rs[0].ok);
        Assert.isTrue(rs[0].message.contains('search_accounts'));
        Assert.isFalse(rs[1].ok);
    }

    @IsTest
    static void pipelineGroupsByStageAndFlagsOverdue() {
        McpPipelineSummary.Request req = new McpPipelineSummary.Request();
        req.mineOnly = true;
        McpPipelineSummary.Result r = McpPipelineSummary.summarise(new List<McpPipelineSummary.Request>{ req })[0];
        Assert.isTrue(r.ok, r.message);
        Assert.isTrue(r.summary.contains('Total: 2 deal(s), $70,000'), r.summary);
        Assert.isTrue(r.summary.contains('OVERDUE'), r.summary);
    }

    @IsTest
    static void pipelineSuggestsWiderViewWhenEmpty() {
        User other = new User(
            ProfileId = UserInfo.getProfileId(), LastName = 'Other', Alias = 'oth',
            Email = 'other@mcp.test', Username = 'other' + DateTime.now().getTime() + '@mcp.test',
            TimeZoneSidKey = 'GMT', LocaleSidKey = 'en_US', EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US'
        );
        insert other;
        System.runAs(other) {
            McpPipelineSummary.Result r = McpPipelineSummary.summarise(
                new List<McpPipelineSummary.Request>{ new McpPipelineSummary.Request() }
            )[0];
            Assert.isTrue(r.ok, r.message);
            Assert.isTrue(r.message.contains('mineOnly=false'), r.message);
        }
    }

    @IsTest
    static void logCallCreatesCompletedCallTask() {
        McpLogCall.Request req = new McpLogCall.Request();
        req.recordId = accountId();
        req.subject = '  Renewal check-in ';
        req.notes = 'Agreed to send pricing by Friday.';
        McpLogCall.Result r = McpLogCall.logCall(new List<McpLogCall.Request>{ req })[0];
        Assert.isTrue(r.ok, r.message);
        Task t = [SELECT Subject, Status, TaskSubtype, WhatId, ActivityDate FROM Task WHERE Id = :r.taskId];
        Assert.areEqual('Renewal check-in', t.Subject);
        Assert.areEqual('Completed', t.Status);
        Assert.areEqual('Call', t.TaskSubtype);
        Assert.areEqual(accountId(), t.WhatId);
        Assert.areEqual(Date.today(), t.ActivityDate);
    }

    @IsTest
    static void logCallOnContactUsesWhoId() {
        McpLogCall.Request req = new McpLogCall.Request();
        req.recordId = [SELECT Id FROM Contact LIMIT 1].Id;
        req.subject = 'Intro';
        McpLogCall.Result r = McpLogCall.logCall(new List<McpLogCall.Request>{ req })[0];
        Assert.isTrue(r.ok, r.message);
        Assert.areEqual(req.recordId, [SELECT WhoId FROM Task WHERE Id = :r.taskId].WhoId);
    }

    @IsTest
    static void logCallRejectsBadInput() {
        McpLogCall.Request noSubject = new McpLogCall.Request();
        noSubject.recordId = accountId();
        McpLogCall.Request badId = new McpLogCall.Request();
        badId.recordId = 'xyz';
        badId.subject = 'x';
        McpLogCall.Request wrongType = new McpLogCall.Request();
        wrongType.recordId = UserInfo.getUserId();
        wrongType.subject = 'x';
        List<McpLogCall.Result> rs = McpLogCall.logCall(new List<McpLogCall.Request>{ noSubject, badId, wrongType });
        for (McpLogCall.Result r : rs) {
            Assert.isFalse(r.ok);
            Assert.isNotNull(r.message);
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Task]);
    }

    @IsTest
    static void helpersFormatAndExplainErrors() {
        Assert.areEqual('-', McpToolSupport.money(null));
        Assert.areEqual('-', McpToolSupport.day(null));
        Assert.areEqual('a, b', McpToolSupport.joinNonBlank(new List<String>{ 'a', null, ' ', 'b' }, ', '));
        Assert.isTrue(McpToolSupport.clip('x'.repeat(7000)).endsWith('(truncated)'));
        Assert.isTrue(McpToolSupport.friendly(new System.NoAccessException()).contains('permission'));
        Assert.isTrue(McpToolSupport.friendly(new CalloutException('boom')).contains('boom'));
        try {
            insert new Account();
        } catch (DmlException e) {
            Assert.isTrue(McpToolSupport.friendly(e).startsWith('Salesforce rejected the change'));
        }
    }

    @IsTest
    static void createLeadFlowCreatesThenDetectsDuplicate() {
        Map<String, Object> input = new Map<String, Object>{
            'firstName' => 'Ravi', 'lastName' => 'Kumar', 'company' => 'Globex',
            'email' => 'ravi@globex.test', 'notes' => 'Met at Dreamforce'
        };
        Flow.Interview first = Flow.Interview.createInterview('Mcp_Create_Lead', input);
        first.start();
        Assert.isTrue((Boolean) first.getVariableValue('ok'), (String) first.getVariableValue('message'));
        Id leadId = (Id) first.getVariableValue('leadId');
        Assert.areEqual('Globex', [SELECT Company FROM Lead WHERE Id = :leadId].Company);

        Flow.Interview second = Flow.Interview.createInterview('Mcp_Create_Lead', input);
        second.start();
        Assert.isFalse((Boolean) second.getVariableValue('ok'));
        Assert.areEqual(leadId, (Id) second.getVariableValue('leadId'), 'returns the existing lead');
        Assert.areEqual(1, [SELECT COUNT() FROM Lead]);
    }
}
