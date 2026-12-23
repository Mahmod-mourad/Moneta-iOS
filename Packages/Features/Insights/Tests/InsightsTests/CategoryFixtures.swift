/// 120 invented merchant names, six English and four Arabic per category. Written before the keyword
/// list, but by the same author, so the numbers measured on them are optimistic.
let categoryFixtures: [(category: String, merchants: String)] = [
    ("Groceries", """
        Carrefour Market|Green Valley Supermarket|Fresh Mart|City Grocery Store|Lidl 2214|\
        Organic Foods Co|سوبر ماركت المدينة|خضار وفاكهة الحاج علي|هايبر وان|بقالة النور
        """),
    ("Dining", """
        Blue Bottle Coffee|Mario's Pizzeria|Sushi House|Burger Station|The Corner Cafe|\
        Starbucks Mall|مطعم الشبراوي|كافيه ريش|كشري التحرير|حلواني العبد
        """),
    ("Transport", """
        Uber Trip|Metro Transit Card|Careem Ride|Shell Fuel Station|City Parking|Bolt.eu|\
        محطة بنزين وطنية|مترو الأنفاق|أوبر|تاكسي المطار
        """),
    ("Shopping", """
        Zara Fashion|Amazon Order|IKEA Store|Decathlon Sports|H&M Outlet|Electronics World|\
        محلات التوحيد|نون للتسوق|ملابس الأمير|معرض الأثاث الحديث
        """),
    ("Rent", """
        Monthly Rent Landlord|Skyline Property Management|Apartment Rent March|\
        Greenfield Estates Lease|Studio Rental Fee|Housing Association Rent|إيجار الشقة|\
        دفعة إيجار المالك|شركة الإسكان|إيجار مكتب
        """),
    ("Utilities", """
        City Power Company|Water Authority|Vodafone Home Internet|Gas Network Bill|Orange Mobile|\
        Electric Ireland|فاتورة الكهرباء|شركة المياه|المصرية للاتصالات|فاتورة الغاز
        """),
    ("Health", """
        Central Pharmacy|Dr. Weber Clinic|SmileCare Dental|Vision Optics|Al Noor Hospital|\
        LabCorp Tests|صيدلية العزبي|عيادة الدكتور حسن|معمل البرج للتحاليل|مستشفى السلام
        """),
    ("Entertainment", """
        Grand Cinema|Steam Games|Concert Tickets Live|Bowling Arena|Theme Park Entry|Vox Movies|\
        سينما مترو|ملاهي دريم بارك|تذاكر حفلة|بلايستيشن ستور
        """),
    ("Subscriptions", """
        Netflix.com|Spotify Premium|iCloud Storage|Gym Membership Monthly|YouTube Premium|\
        Adobe Creative Cloud|اشتراك نتفليكس|اشتراك شاهد|اشتراك الجيم|أنغامي بلس
        """),
    ("Travel", """
        Lufthansa Airlines|Booking.com Hotel|Airbnb Stay|Emirates Flight|Hertz Car Rental Airport|\
        Hostel Central|مصر للطيران|فندق النيل|حجز رحلة الغردقة|شركة السياحة
        """),
    ("Income", """
        Salary Payment ACME|Payroll Deposit|Freelance Invoice Paid|Tax Refund|Dividend Payout|\
        Bonus Transfer In|مرتب شهر مارس|إيداع الراتب|مكافأة سنوية|أرباح استثمار
        """),
    ("Transfer", """
        Transfer to Savings|Sent to Omar|Internal Transfer|Wire to Own Account|P2P Sam K|\
        Standing Order Savings|تحويل إلى التوفير|تحويل لأحمد|حوالة بنكية|إنستاباي لمحمد
        """)
]
