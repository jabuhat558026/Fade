import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';

const projectId = 'demo-fade-rules';
const date = new Date();
date.setDate(date.getDate() + 2);
date.setHours(12, 0, 0, 0);
const dateKey = [
  date.getFullYear().toString().padStart(4, '0'),
  (date.getMonth() + 1).toString().padStart(2, '0'),
  date.getDate().toString().padStart(2, '0'),
].join('');
const timeKey = '1200';
const appointmentAt = Timestamp.fromDate(date);
const slotId = `barber-1_${dateKey}_${timeKey}`;
const environment = await initializeTestEnvironment({
  projectId,
  firestore: {
    rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
  },
});

beforeEach(async () => {
  await environment.clearFirestore();
  await seedData();
});

after(async () => {
  await environment.cleanup();
});

describe('Firestore role security', () => {
  it('prevents a customer from promoting their own role', async () => {
    const customer = environment.authenticatedContext('customer-1').firestore();
    await assertFails(
      updateDoc(doc(customer, 'users', 'customer-1'), { role: 'admin' }),
    );
    const attacker = environment.authenticatedContext('attacker').firestore();
    await assertFails(
      setDoc(doc(attacker, 'users', 'attacker'), {
        uid: 'attacker',
        fullName: 'Attacker',
        email: 'attacker@example.com',
        phone: '',
        profileImage: '',
        profileImagePublicId: '',
        role: 'admin',
        assignedBarbershopId: null,
        status: 'active',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('prevents a manager from changing another shop’s service', async () => {
    const manager = environment.authenticatedContext('manager-1').firestore();
    await assertFails(
      updateDoc(doc(manager, 'services', 'other-service'), {
        name: 'Unauthorized edit',
      }),
    );
  });

  it('limits customer booking reads to their own records', async () => {
    const customer = environment.authenticatedContext('customer-1').firestore();
    await assertFails(getDoc(doc(customer, 'bookings', 'other-booking')));
  });

  it('allows customers to update only their own favorite lists', async () => {
    const customer = environment.authenticatedContext('customer-1').firestore();
    await assertSucceeds(
      updateDoc(doc(customer, 'users', 'customer-1'), {
        favoriteShopIds: ['shop-1'],
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(customer, 'users', 'customer-2'), {
        favoriteShopIds: ['shop-1'],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('blocks inactive managers from managing their shop', async () => {
    await environment.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'users', 'manager-1'), {
        status: 'inactive',
      });
    });
    const manager = environment.authenticatedContext('manager-1').firestore();
    await assertFails(
      updateDoc(doc(manager, 'services', 'service-1'), {
        name: 'Inactive manager edit',
      }),
    );
  });
});

describe('Atomic booking slots', () => {
  it('allows customers to book with Pay in shop', async () => {
    const bookingId = await reserveSlot('customer-1', 'Pay in shop');
    const admin = environment.authenticatedContext('admin-1').firestore();
    const booking = await getDoc(doc(admin, 'bookings', bookingId));

    assert.equal(booking.data().paymentMethod, 'Pay in shop');
    assert.equal(booking.data().paymentStatus, 'pending');
    assert.equal(booking.data().bookingStatus, 'pending');
  });

  it('allows only one concurrent booking and releases a cancelled slot', async () => {
    const outcomes = await Promise.allSettled([
      reserveSlot('customer-1'),
      reserveSlot('customer-2'),
    ]);
    const successful = outcomes.filter((outcome) => outcome.status === 'fulfilled');
    assert.equal(successful.length, 1);
    const bookingId = successful[0].value;

    const firstCustomer = environment
      .authenticatedContext('customer-1')
      .firestore();
    const secondCustomer = environment
      .authenticatedContext('customer-2')
      .firestore();
    const adminDb = environment.authenticatedContext('admin-1').firestore();
    const bookingRef = doc(adminDb, 'bookings', bookingId);
    const bookingSnapshot = await getDoc(bookingRef);
    const ownerId = bookingSnapshot.data().customerId;
    const ownerDb = ownerId === 'customer-1' ? firstCustomer : secondCustomer;

    await assertSucceeds(
      runTransaction(ownerDb, async (transaction) => {
        const ownedBooking = doc(ownerDb, 'bookings', bookingId);
        const slot = doc(ownerDb, 'barberSlots', slotId);
        await transaction.get(ownedBooking);
        await transaction.get(slot);
        transaction.update(ownedBooking, {
          bookingStatus: 'cancelled',
          updatedAt: serverTimestamp(),
        });
        transaction.update(slot, {
          status: 'available',
          bookingId: null,
          customerId: null,
        });
      }),
    );

    const newOwner = ownerId === 'customer-1' ? 'customer-2' : 'customer-1';
    await reserveSlot(newOwner);
    const slotSnapshot = await getDoc(doc(adminDb, 'barberSlots', slotId));
    assert.equal(slotSnapshot.data().status, 'booked');
    const allBookings = await getDocs(collection(adminDb, 'bookings'));
    assert.equal(
      allBookings.docs.filter((booking) => booking.data().slotId === slotId).length,
      2,
    );
  });

  it('blocks inactive customers from creating bookings', async () => {
    await environment.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'users', 'customer-1'), {
        status: 'inactive',
      });
    });
    await assert.rejects(() => reserveSlot('customer-1'));
  });
});

async function reserveSlot(customerId, paymentMethod = 'GCash') {
  const db = environment.authenticatedContext(customerId).firestore();
  const bookingRef = doc(collection(db, 'bookings'));
  const slotRef = doc(db, 'barberSlots', slotId);

  await runTransaction(db, async (transaction) => {
    const slot = await transaction.get(slotRef);
    const shop = await transaction.get(doc(db, 'barbershops', 'shop-1'));
    const service = await transaction.get(doc(db, 'services', 'service-1'));
    const barber = await transaction.get(doc(db, 'barbers', 'barber-1'));
    const customer = await transaction.get(doc(db, 'users', customerId));
    assert.equal(slot.data().status, 'available');

    transaction.update(slotRef, {
      status: 'booked',
      bookingId: bookingRef.id,
      customerId,
    });
    transaction.set(bookingRef, {
      customerId,
      customerName: customer.data().fullName,
      barbershopId: 'shop-1',
      barbershopName: shop.data().name,
      serviceId: 'service-1',
      serviceName: service.data().name,
      barberId: 'barber-1',
      barberName: barber.data().fullName,
      slotId,
      appointmentDate: dateKey,
      appointmentTime: timeKey,
      appointmentAt,
      price: 25,
      paymentMethod,
      bookingStatus: 'pending',
      paymentStatus: 'pending',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  });
  return bookingRef.id;
}

async function seedData() {
  await environment.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const documents = [
      ['users/customer-1', user('customer-1', 'customer', 'Customer One')],
      ['users/customer-2', user('customer-2', 'customer', 'Customer Two')],
      [
        'users/manager-1',
        {
          ...user('manager-1', 'manager', 'Manager One'),
          assignedBarbershopId: 'shop-1',
        },
      ],
      ['users/admin-1', user('admin-1', 'admin', 'Admin')],
      [
        'barbershops/shop-1',
        { name: 'Fade One', status: 'active', managerId: 'manager-1' },
      ],
      [
        'barbershops/shop-2',
        { name: 'Fade Two', status: 'active', managerId: null },
      ],
      [
        'services/service-1',
        {
          name: 'Classic Cut',
          price: 25,
          duration: 30,
          status: 'active',
          barbershopId: 'shop-1',
        },
      ],
      [
        'services/other-service',
        {
          name: 'Other Service',
          price: 30,
          status: 'active',
          barbershopId: 'shop-2',
        },
      ],
      [
        'barbers/barber-1',
        {
          fullName: 'Barber One',
          status: 'active',
          barbershopId: 'shop-1',
        },
      ],
      [
        `barberSlots/${slotId}`,
        {
          barberId: 'barber-1',
          barbershopId: 'shop-1',
          date: dateKey,
          time: timeKey,
          appointmentAt,
          status: 'available',
          bookingId: null,
          customerId: null,
          blockedByBookingId: null,
          createdAt: serverTimestamp(),
        },
      ],
      [
        'bookings/other-booking',
        {
          customerId: 'customer-2',
          barbershopId: 'shop-1',
          bookingStatus: 'pending',
        },
      ],
    ];
    for (const [path, data] of documents) {
      await setDoc(doc(db, path), data);
    }
  });
}

function user(uid, role, fullName) {
  return {
    uid,
    fullName,
    email: `${uid}@example.com`,
    phone: '',
    profileImage: '',
    profileImagePublicId: '',
    role,
    assignedBarbershopId: null,
    status: 'active',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}
