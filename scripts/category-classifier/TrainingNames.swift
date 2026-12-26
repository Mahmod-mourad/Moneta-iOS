/// Invented names to train on. None of them is in the test fixtures; the script checks that. The same
/// author wrote both lists, so they are more alike than real bank data would be.
let trainingNames: [(category: String, names: String)] = [
    ("Groceries", """
        Aldi Sud|Rewe City|Tesco Express|Edeka Center|Whole Foods|Corner Grocer|Family Supermarket|Daily Market|\
        Fruit and Veg Stall|Butcher Shop|Spinneys|Kazyon Discount|Bakery and Milk|Asian Food Market|\
        سعودي ماركت|بقالة الحي|سوبر ماركت خير زمان|جزارة المدينة|مخبز البركة|فاكهاني السوق|أسواق العثيم|لحوم ودواجن
        """),
    ("Dining", """
        Pizza Hut|McDonalds|Costa Coffee|Thai Garden Restaurant|Kebab House|Noodle Bar|Cafe Central|Bistro 21|\
        Ice Cream Parlour|Steakhouse Grill|Bagel Cafe|Tapas Bar|Dominos Pizza|Tea Room|\
        مطعم البرنس|قهوة الفيشاوي|كافيه المدينة|بيتزا روما|فول وطعمية|مشويات الحاتي|عصائر الفارس|مطعم أسماك
        """),
    ("Transport", """
        Lyft Ride|City Taxi|BVG Ticket|Deutsche Bahn Regional|Total Petrol Station|BP Fuel|Airport Parking Garage|\
        Bus Pass Monthly|Train Ticket|Swvl Bus|Scooter Ride|Car Wash|Toll Road|Tram Ticket|\
        تاكسي القاهرة|تذكرة أتوبيس|محطة وقود موبيل|جراج السيارات|تذكرة قطار|كريم توصيل|رسوم طريق|سويفل
        """),
    ("Shopping", """
        Primark|Nike Shop|MediaMarkt|Ebay Purchase|H and M|Uniqlo|Shoe Shop|Furniture Store|Book Shop|Apple Store|\
        Jewellery Shop|Department Store|Toy Shop|Home Decor|\
        جوميا|محل أحذية|مكتبة الشروق|أثاث منزلي|متجر إلكترونيات|ملابس أطفال|هدايا وألعاب|مول العرب
        """),
    ("Rent", """
        Rent Payment|Flat Rent April|Landlord Transfer Rent|House Lease|Room Rent|City Housing Rent|Office Rent|\
        Rent and Service Charge|Property Letting Agency|Tenancy Payment|Estate Agents Rent|Warm Rent|\
        Apartment Lease|Monthly Lease|\
        إيجار شهر يناير|إيجار البيت|إيجار غرفة|مالك العقار|عقد إيجار|إيجار المحل|سكن شهري|دفعة السكن
        """),
    ("Utilities", """
        Electricity Bill|Water Bill|Telekom Internet|Gas Supplier|Vodafone Bill|O2 Mobile|Heating Costs|\
        Waste Collection|Energy Company|Broadband Provider|Phone Bill|Etisalat Mobile|Power Grid|Sewage Fees|\
        كهرباء جنوب القاهرة|فاتورة المياه|فاتورة الإنترنت|فاتورة التليفون|شركة الغاز|فودافون فاتورة|اتصالات محمول|رسوم نظافة
        """),
    ("Health", """
        Dentist|City Hospital|Family Doctor|Eye Clinic|DM Pharmacy|Physiotherapy|Blood Test Lab|Medical Center|\
        Apotheke|Orthopedic Clinic|Vaccination Center|Hearing Aids|Skin Clinic|X-Ray Center|\
        صيدلية سيف|دكتور أسنان|مستشفى دار الفؤاد|عيادة عيون|معمل المختبر|مركز أشعة|علاج طبيعي|نظارات طبية
        """),
    ("Entertainment", """
        Cinema City|Odeon Movies|PlayStation Network|Nintendo eShop|Theatre Tickets|Museum Entry|Zoo Tickets|\
        Escape Room|Football Match Tickets|Arcade Games|Comedy Club|Water Park|Karaoke Night|Festival Ticket|\
        سينما الشعب|تذاكر مسرح|حديقة الحيوان|مدينة الألعاب|تذكرة مباراة|متحف|ألعاب فيديو|حفلة غنائية
        """),
    ("Subscriptions", """
        Disney Plus|Apple Music|Amazon Prime|Google One|Dropbox Plus|Microsoft 365|Newspaper Subscription|\
        HBO Max|Audible Membership|Fitness Club Membership|ChatGPT Plus|Magazine Subscription|Canva Pro|Deezer|\
        اشتراك يوتيوب|اشتراك نادي|اشتراك جريدة|واتش ات|اشتراك سنوي|باقة شاهد|تجديد اشتراك|اشتراك موسيقى
        """),
    ("Travel", """
        Ryanair|EgyptAir|Hilton Hotel|Marriott|Expedia Trip|Sixt Car Rental|Turkish Airlines|Travel Agency|\
        Holiday Resort|Cruise Line|Airport Hotel|Visa Application Fee|Flight Ticket|Guest House|\
        تذكرة طيران|فندق هيلتون|حجز فندق|رحلة شرم الشيخ|مكتب سياحة|تأشيرة سفر|طيران الإمارات|منتجع سياحي
        """),
    ("Income", """
        Monthly Salary|Wages|Salary December|Employer Payment|Client Payment Received|Interest Earned|Pension|\
        Cashback Received|Tax Return Refund|Commission Paid|Scholarship|Annual Bonus|Payroll ACME|Royalties|\
        مرتب ديسمبر|راتب الشركة|حافز شهري|معاش|عمولة|أرباح أسهم|دفعة من عميل|مكافأة
        """),
    ("Transfer", """
        Bank Transfer|Transfer to Anna|Sent to Ahmed|Own Account Transfer|Savings Transfer|Wire Transfer|\
        PayPal Transfer|Money Sent|Transfer from Checking|Family Transfer|Standing Order|P2P Payment Lea|\
        Wise Transfer|To Savings Account|\
        تحويل بنكي|تحويل إلى سارة|تحويل من حسابي|حوالة إلى الأهل|إنستاباي|تحويل فودافون كاش|تحويل للحساب الجاري|حوالة
        """)
]
