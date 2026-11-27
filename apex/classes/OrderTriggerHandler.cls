public with sharing class OrderTriggerHandler {

    public static void handleBeforeInsert(List<Vehicle_Order__c> newOrders) {
        validateStock(newOrders);
        assignNearestDealer(newOrders);
    }

    public static void handleBeforeUpdate(List<Vehicle_Order__c> newOrders, Map<Id, Vehicle_Order__c> oldMap) {
        validateStock(newOrders);
        assignNearestDealer(newOrders);
    }

    // Prevents placing an order if Vehicle is Out of Stock (Stock_Quantity__c < Quantity__c)
    // Only validates non-Pending orders (e.g., when trying to confirm or directly insert confirmed)
    private static void validateStock(List<Vehicle_Order__c> orders) {
        Set<Id> vehicleIds = new Set<Id>();
        for (Vehicle_Order__c o : orders) {
            if (o.Vehicle__c != null) {
                vehicleIds.add(o.Vehicle__c);
            }
        }
        if (vehicleIds.isEmpty()) {
            return;
        }
        Map<Id, Vehicle__c> vehicles = new Map<Id, Vehicle__c>(
            [SELECT Id, Stock_Quantity__c FROM Vehicle__c WHERE Id IN :vehicleIds]
        );
        for (Vehicle_Order__c o : orders) {
            if (o.Vehicle__c == null || o.Status__c == 'Pending') {
                continue;
            }
            Vehicle__c v = vehicles.get(o.Vehicle__c);
            if (v == null) {
                continue;
            }
            Decimal wanted = (o.Quantity__c == null) ? 1 : o.Quantity__c;
            Decimal stock = (v.Stock_Quantity__c == null) ? 0 : v.Stock_Quantity__c;
            if (stock < wanted) {
                o.addError('This vehicle is out of stock. Please choose another vehicle.');
            }
        }
    }

    // Fills Dealer from the customer's Pincode, then City
    private static void assignNearestDealer(List<Vehicle_Order__c> orders) {
        Set<Id> customerIds = new Set<Id>();
        for (Vehicle_Order__c o : orders) {
            if (o.Dealer__c == null && o.Customer__c != null) {
                customerIds.add(o.Customer__c);
            }
        }
        if (customerIds.isEmpty()) {
            return;
        }
        Map<Id, Vehicle_Customer__c> customers = new Map<Id, Vehicle_Customer__c>(
            [SELECT Id, City__c, Pincode__c FROM Vehicle_Customer__c WHERE Id IN :customerIds]
        );
        Set<String> pincodes = new Set<String>();
        Set<String> cities = new Set<String>();
        for (Vehicle_Customer__c c : customers.values()) {
            if (c.Pincode__c != null) {
                pincodes.add(c.Pincode__c);
            }
            if (c.City__c != null) {
                cities.add(c.City__c);
            }
        }
        Map<String, Id> dealerByPincode = new Map<String, Id>();
        Map<String, Id> dealerByCity = new Map<String, Id>();
        for (Vehicle_Dealer__c d : [SELECT Id, City__c, Pincode__c FROM Vehicle_Dealer__c
                                     WHERE Pincode__c IN :pincodes OR City__c IN :cities]) {
            if (d.Pincode__c != null && !dealerByPincode.containsKey(d.Pincode__c)) {
                dealerByPincode.put(d.Pincode__c, d.Id);
            }
            if (d.City__c != null && !dealerByCity.containsKey(d.City__c)) {
                dealerByCity.put(d.City__c, d.Id);
            }
        }
        for (Vehicle_Order__c o : orders) {
            if (o.Dealer__c != null || o.Customer__c == null) {
                continue;
            }
            Vehicle_Customer__c c = customers.get(o.Customer__c);
            if (c == null) {
                continue;
            }
            if (c.Pincode__c != null && dealerByPincode.containsKey(c.Pincode__c)) {
                o.Dealer__c = dealerByPincode.get(c.Pincode__c);
            } else if (c.City__c != null && dealerByCity.containsKey(c.City__c)) {
                o.Dealer__c = dealerByCity.get(c.City__c);
            }
        }
    }
}
