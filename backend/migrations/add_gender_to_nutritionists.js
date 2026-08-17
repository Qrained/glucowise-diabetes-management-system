/**
 * Migration: Add gender column to nutritionists and nutritionist_applications tables
 * Also populates existing records with gender based on first name patterns
 */

const db = require('../config/db');

// Common male and female first names for inference
const maleNames = ['john', 'michael', 'david', 'james', 'robert', 'william', 'richard', 'joseph', 'thomas', 'charles',
                   'daniel', 'matthew', 'anthony', 'mark', 'donald', 'steven', 'paul', 'andrew', 'joshua', 'kenneth',
                   'kevin', 'brian', 'george', 'edward', 'ronald', 'timothy', 'jason', 'jeffrey', 'ryan', 'jacob',
                   'gary', 'nicholas', 'eric', 'jonathan', 'stephen', 'larry', 'justin', 'scott', 'brandon', 'benjamin',
                   'samuel', 'raymond', 'gregory', 'alexander', 'patrick', 'frank', 'dennis', 'jerry', 'tyler', 'aaron',
                   'jose', 'adam', 'henry', 'nathan', 'douglas', 'zachary', 'peter', 'kyle', 'walter', 'ethan',
                   'ahmad', 'ali', 'mohammed', 'hassan', 'omar', 'khalid', 'yusuf', 'ibrahim', 'adam', 'ismail', 
                   'alfredo', 'avery', 'harper'];

const femaleNames = ['mary', 'patricia', 'jennifer', 'linda', 'barbara', 'elizabeth', 'susan', 'jessica', 'sarah', 'karen',
                     'nancy', 'lisa', 'betty', 'margaret', 'sandra', 'ashley', 'kimberly', 'emily', 'donna', 'michelle',
                     'dorothy', 'carol', 'amanda', 'melissa', 'deborah', 'stephanie', 'rebecca', 'sharon', 'laura', 'cynthia',
                     'kathleen', 'amy', 'angela', 'shirley', 'anna', 'brenda', 'pamela', 'emma', 'nicole', 'helen',
                     'samantha', 'katherine', 'christine', 'debra', 'rachel', 'carolyn', 'janet', 'catherine', 'maria', 'heather',
                     'diane', 'ruth', 'julie', 'olivia', 'joyce', 'virginia', 'victoria', 'kelly', 'lauren', 'christina',
                     'aisha', 'fatima', 'zainab', 'maryam', 'khadija', 'amina', 'sara', 'noor', 'hana', 'layla',
                     'rachelle', 'lorna', 'laurice', 'samira', 'henrietta'];

function inferGenderFromName(fullName) {
    if (!fullName) return null;
    
    // Get first name and normalize
    const firstName = fullName.trim().split(/\s+/)[0].toLowerCase();
    
    // Check against known names
    if (maleNames.includes(firstName)) {
        return 'Male';
    }
    if (femaleNames.includes(firstName)) {
        return 'Female';
    }
    
    // If no match found, return null (will be left empty)
    return null;
}

async function migrate() {
    console.log('🔄 Starting gender column migration...');
    
    try {
        // Check and add gender column to nutritionists table
        console.log('📝 Checking gender column in nutritionists table...');
        const [nutritionistsColumns] = await db.promise().query(`
            SHOW COLUMNS FROM nutritionists LIKE 'gender'
        `);
        
        if (nutritionistsColumns.length === 0) {
            await db.promise().query(`
                ALTER TABLE nutritionists 
                ADD COLUMN gender VARCHAR(10) NULL AFTER phone
            `);
            console.log('✅ Gender column added to nutritionists table');
        } else {
            console.log('ℹ️  Gender column already exists in nutritionists table');
        }
        
        // Check and add gender column to nutritionist_applications table
        console.log('📝 Checking gender column in nutritionist_applications table...');
        const [applicationsColumns] = await db.promise().query(`
            SHOW COLUMNS FROM nutritionist_applications LIKE 'gender'
        `);
        
        if (applicationsColumns.length === 0) {
            await db.promise().query(`
                ALTER TABLE nutritionist_applications 
                ADD COLUMN gender VARCHAR(10) NULL AFTER phone
            `);
            console.log('✅ Gender column added to nutritionist_applications table');
        } else {
            console.log('ℹ️  Gender column already exists in nutritionist_applications table');
        }
        
        // Get all nutritionists without gender
        console.log('🔍 Fetching nutritionists without gender...');
        const [nutritionists] = await db.promise().query(`
            SELECT id, full_name 
            FROM nutritionists 
            WHERE gender IS NULL OR gender = ''
        `);
        console.log(`📊 Found ${nutritionists.length} nutritionists to update`);
        
        // Update each nutritionist
        let maleCount = 0;
        let femaleCount = 0;
        let unknownCount = 0;
        
        for (const nutritionist of nutritionists) {
            const gender = inferGenderFromName(nutritionist.full_name);
            
            if (gender) {
                await db.promise().query(
                    'UPDATE nutritionists SET gender = ? WHERE id = ?',
                    [gender, nutritionist.id]
                );
                
                if (gender === 'Male') maleCount++;
                else if (gender === 'Female') femaleCount++;
                
                console.log(`✅ Updated: ${nutritionist.full_name} → ${gender}`);
            } else {
                unknownCount++;
                console.log(`⚠️  Unknown: ${nutritionist.full_name} (gender not inferred)`);
            }
        }
        
        // Get all applications without gender
        console.log('\n🔍 Fetching applications without gender...');
        const [applications] = await db.promise().query(`
            SELECT id, full_name 
            FROM nutritionist_applications 
            WHERE gender IS NULL OR gender = ''
        `);
        console.log(`📊 Found ${applications.length} applications to update`);
        
        // Update each application
        let appMaleCount = 0;
        let appFemaleCount = 0;
        let appUnknownCount = 0;
        
        for (const app of applications) {
            const gender = inferGenderFromName(app.full_name);
            
            if (gender) {
                await db.promise().query(
                    'UPDATE nutritionist_applications SET gender = ? WHERE id = ?',
                    [gender, app.id]
                );
                
                if (gender === 'Male') appMaleCount++;
                else if (gender === 'Female') appFemaleCount++;
                
                console.log(`✅ Updated: ${app.full_name} → ${gender}`);
            } else {
                appUnknownCount++;
                console.log(`⚠️  Unknown: ${app.full_name} (gender not inferred)`);
            }
        }
        
        console.log('\n' + '='.repeat(60));
        console.log('✅ Migration completed successfully!');
        console.log('='.repeat(60));
        console.log('📊 Nutritionists Summary:');
        console.log(`   - Male: ${maleCount}`);
        console.log(`   - Female: ${femaleCount}`);
        console.log(`   - Unknown: ${unknownCount}`);
        console.log('\n📊 Applications Summary:');
        console.log(`   - Male: ${appMaleCount}`);
        console.log(`   - Female: ${appFemaleCount}`);
        console.log(`   - Unknown: ${appUnknownCount}`);
        console.log('='.repeat(60));
        
        process.exit(0);
    } catch (error) {
        console.error('❌ Migration failed:', error);
        process.exit(1);
    }
}

// Run migration
migrate();
