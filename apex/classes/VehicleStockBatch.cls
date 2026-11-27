public with sharing class VehicleStockBatch implements Database.Batchable<sObject>, Database.Stateful {

    private List<String> outOfStockNames = new List<String>();

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            [SELECT Id, Name, Status__c, Stock_Quantity__c FROM Vehicle__c WHERE Status__c != 'Sold']
        );
    }

    public void execute(Database.BatchableContext bc, List<Vehicle__c> scope) {
        List<Vehicle__c> toUpdate = new List<Vehicle__c>();
        for (Vehicle__c v : scope) {
            Decimal stock = (v.Stock_Quantity__c == null) ? 0 : v.Stock_Quantity__c;
            String newStatus = (stock > 0) ? 'Available' : 'Out of Stock';
            if (newStatus == 'Out of Stock') {
                outOfStockNames.add(v.Name);
            }
            if (v.Status__c != newStatus) {
                v.Status__c = newStatus;
                toUpdate.add(v);
            }
        }
        if (!toUpdate.isEmpty()) {
            update toUpdate;
        }
    }

    public void finish(Database.BatchableContext bc) {
        if (outOfStockNames.isEmpty()) {
            return;
        }
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ UserInfo.getUserEmail() });
        mail.setSubject('Stock Replenishment Needed');
        mail.setPlainTextBody('These vehicles are out of stock: ' + String.join(outOfStockNames, ', '));
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }
}
